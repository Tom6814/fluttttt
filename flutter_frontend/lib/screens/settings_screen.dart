import 'dart:convert';

import 'package:flutter/material.dart';

import '../main.dart';
import '../state/app_settings.dart';
import '../widgets/section_card.dart';
import '../widgets/status_banner.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _loading = false;
  String? _err;
  String? _hint;
  final _sysProxyCtrl = TextEditingController();
  final _saveUriCtrl = TextEditingController();
  final _adminPwdCtrl = TextEditingController();
  final _requestPwdCtrl = TextEditingController();
  final _imageHostCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _sysProxyCtrl.dispose();
    _saveUriCtrl.dispose();
    _adminPwdCtrl.dispose();
    _requestPwdCtrl.dispose();
    _imageHostCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
      _hint = null;
    });
    try {
      final rep = await context.biuApi.getJson('api/picsive/sys/config/get/');
      if (rep['code'] != 1) throw Exception((rep['msg'] ?? 'failed').toString());
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final merged = (msg['merged'] as Map?)?.cast<String, dynamic>() ?? const {};
      final sys = (merged['sys'] as Map?)?.cast<String, dynamic>() ?? const {};
      final biu = (merged['biu'] as Map?)?.cast<String, dynamic>() ?? const {};
      final dl = ((biu['download'] as Map?)?.cast<String, dynamic>()) ?? const {};
      _sysProxyCtrl.text = (sys['proxy'] ?? '').toString();
      _saveUriCtrl.text = (dl['saveURI'] ?? '').toString();
      _imageHostCtrl.text = (dl['imageHost'] ?? '').toString();
      _adminPwdCtrl.text = (sys['adminPassword'] ?? '').toString();
      setState(() {
        _hint = (msg['custom_path'] ?? '').toString();
      });
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _loading = true;
      _err = null;
      _hint = null;
    });
    try {
      final updates = <String, dynamic>{
        'sys.proxy': _sysProxyCtrl.text.trim(),
        'biu.download.saveURI': _saveUriCtrl.text.trim(),
        'biu.download.imageHost': _imageHostCtrl.text.trim(),
        'sys.adminPassword': _adminPwdCtrl.text.trim(),
      };
      final body = <String, String>{
        'data': jsonEncode(updates),
      };
      final pwd = _requestPwdCtrl.text.trim();
      if (pwd.isNotEmpty) body['password'] = pwd;

      final rep = await context.biuApi.postForm(
        'api/picsive/sys/config/set/',
        body: body,
      );
      if (rep['code'] != 1) throw Exception((rep['msg'] ?? 'failed').toString());
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final need = (msg['need_restart'] as List?)?.map((e) => e.toString()).toList() ?? const [];
      setState(() {
        _hint = '已保存到：${(msg['custom_path'] ?? '').toString()}${need.isEmpty ? '' : '（需重启：${need.join(",")}）'}';
      });
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.appSettings;
    return CustomScrollView(
      slivers: [
        SliverAppBar.large(
          title: const Text('设置'),
          actions: [
            IconButton(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
              tooltip: '刷新',
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (_loading) const LinearProgressIndicator(),
              if (_err != null) ...[
                const SizedBox(height: 12),
                StatusBanner(
                  icon: Icons.error_outline,
                  title: '加载失败',
                  subtitle: _err!,
                  color: Theme.of(context).colorScheme.errorContainer,
                ),
              ],
              if (_hint != null && _hint!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                StatusBanner(icon: Icons.info_outline, title: '配置文件', subtitle: _hint!),
              ],
              const SizedBox(height: 12),
              SectionCard(
                title: const Text('外观'),
                child: Column(
                  children: [
                    DropdownButtonFormField<ThemeModeSetting>(
                      initialValue: settings.themeModeSetting,
                      decoration: const InputDecoration(labelText: '暗色模式'),
                      items: ThemeModeSetting.values
                          .map((e) => DropdownMenuItem(value: e, child: Text(AppSettings.themeModeNames[e] ?? e.name)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        settings.setThemeMode(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: settings.themeSeed,
                      decoration: const InputDecoration(labelText: '主题颜色'),
                      items: AppSettings.seedPresets.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Row(
                                children: [
                                  Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: e.value,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(AppSettings.seedPresetNames[e.key] ?? e.key),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        settings.setThemeSeed(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<GalleryDisplayMode>(
                      initialValue: settings.galleryDisplayMode,
                      decoration: const InputDecoration(labelText: '列表显示方式'),
                      items: GalleryDisplayMode.values
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(AppSettings.galleryDisplayModeNames[e] ?? e.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        settings.setGalleryDisplayMode(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      title: const Text('自动加载下一页'),
                      subtitle: const Text('关闭后，需要在底部点击加载更多'),
                      value: settings.galleryAutoLoadMore,
                      onChanged: (v) => settings.setGalleryAutoLoadMore(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                title: const Text('图片与详情页'),
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: settings.imageQualityOrder,
                      decoration: const InputDecoration(labelText: '图片质量优先级'),
                      items: AppSettings.imageQualityOrderNames.entries
                          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        settings.setImageQualityOrder(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ImageQuality>(
                      initialValue: settings.detailDefaultQuality,
                      decoration: const InputDecoration(labelText: '详情页默认图片清晰度'),
                      items: ImageQuality.values
                          .map((e) => DropdownMenuItem(value: e, child: Text(AppSettings.imageQualityNames[e] ?? e.name)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        settings.setDetailDefaultQuality(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<DetailImagePolicy>(
                      initialValue: settings.detailImagePolicy,
                      decoration: const InputDecoration(labelText: '详情页原图策略'),
                      items: DetailImagePolicy.values
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(AppSettings.detailImagePolicyNames[e] ?? e.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        settings.setDetailImagePolicy(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Card(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('详情页预加载数量'),
                                  SizedBox(height: 2),
                                  Text('进入详情页后预先缓存后续图片', style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => settings.setDetailPrefetchCount(settings.detailPrefetchCount - 1),
                              icon: const Icon(Icons.remove),
                            ),
                            Text('${settings.detailPrefetchCount}'),
                            IconButton(
                              onPressed: () => settings.setDetailPrefetchCount(settings.detailPrefetchCount + 1),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                title: const Text('后端配置'),
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey('imageHost:${_imageHostCtrl.text}'),
                      initialValue: _imageHostCtrl.text.isEmpty
                          ? ''
                          : (_imageHostCtrl.text == 'https://i.pximg.net' ||
                                  _imageHostCtrl.text == 'https://i.pixiv.re' ||
                                  _imageHostCtrl.text == 'https://i.pixiv.cat')
                              ? _imageHostCtrl.text
                              : 'custom',
                      decoration: const InputDecoration(
                        labelText: '图片服务器（反代）',
                        helperText: '影响图片预览与后端下载：留空=自动；i.pixiv.re 通常无需代理',
                      ),
                      items: const [
                        DropdownMenuItem(value: '', child: Text('自动（默认）')),
                        DropdownMenuItem(value: 'https://i.pximg.net', child: Text('官方 i.pximg.net')),
                        DropdownMenuItem(value: 'https://i.pixiv.re', child: Text('反代 i.pixiv.re（推荐）')),
                        DropdownMenuItem(value: 'https://i.pixiv.cat', child: Text('反代 i.pixiv.cat')),
                        DropdownMenuItem(value: 'custom', child: Text('自定义...')),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        if (v == 'custom') {
                          setState(() {});
                          return;
                        }
                        _imageHostCtrl.text = v;
                        setState(() {});
                      },
                    ),
                    if ((_imageHostCtrl.text.isNotEmpty) &&
                        _imageHostCtrl.text != 'https://i.pximg.net' &&
                        _imageHostCtrl.text != 'https://i.pixiv.re' &&
                        _imageHostCtrl.text != 'https://i.pixiv.cat') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _imageHostCtrl,
                        decoration: const InputDecoration(
                          labelText: 'biu.download.imageHost（自定义）',
                          helperText: '例：https://i.pixiv.re  或  https://i.pximg.net',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _sysProxyCtrl,
                      decoration: const InputDecoration(
                        labelText: 'sys.proxy',
                        helperText: '留空=自动；no=不使用；或 http://127.0.0.1:1080/',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _saveUriCtrl,
                      decoration: const InputDecoration(
                        labelText: 'biu.download.saveURI',
                        helperText: '以 / 结尾，支持 {ROOTPATH}/{HOMEPATH} 等变量',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _adminPwdCtrl,
                      decoration: const InputDecoration(
                        labelText: 'sys.adminPassword（可选）',
                        helperText: '设置后可允许非本机写操作（需请求带 password）',
                      ),
                      obscureText: true,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _requestPwdCtrl,
                      decoration: const InputDecoration(
                        labelText: 'password（仅远程访问时需要）',
                      ),
                      obscureText: true,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _loading ? null : _save,
                        child: const Text('保存到 config.yml'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ],
    );
  }
}
