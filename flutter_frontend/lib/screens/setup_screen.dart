import 'package:flutter/material.dart';

import '../main.dart';
import '../models/biu_state.dart';
import '../utils/open_url.dart';
import '../widgets/section_card.dart';
import '../widgets/status_banner.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  bool _loading = false;
  String? _err;
  BiuState? _state;
  String? _sessionId;
  String? _loginUrl;
  final _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _err = null);
    try {
      final rep = await context.biuApi.getJson('api/picsive/sys/state/');
      setState(() => _state = BiuState.fromApi(rep));
    } catch (e) {
      setState(() => _err = e.toString());
    }
  }

  Future<void> _networkCheck() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final rep = await context.biuApi.getJson(
        'api/picsive/sys/setup/network_check/',
        query: {'proxy': 'auto'},
      );
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final ok = msg['ok'] == true;
      final used = (msg['used_proxy'] ?? '').toString();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ok ? '网络可用（${used.isEmpty ? "直连" : used}）' : '无法访问 Pixiv.net')),
      );
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _beginLogin() async {
    setState(() {
      _loading = true;
      _err = null;
      _sessionId = null;
      _loginUrl = null;
    });
    try {
      final rep = await context.biuApi.getJson('api/picsive/sys/setup/login_begin/');
      if (rep['code'] != 1) {
        throw Exception((rep['msg'] ?? 'failed').toString());
      }
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final sessionId = (msg['session_id'] ?? '').toString();
      final loginUrl = (msg['login_url'] ?? '').toString();
      setState(() {
        _sessionId = sessionId;
        _loginUrl = loginUrl;
      });
      if (loginUrl.isNotEmpty) {
        openUrl(loginUrl);
      }
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _finishLogin() async {
    final sessionId = _sessionId;
    final code = _codeCtrl.text.trim();
    if (sessionId == null || sessionId.isEmpty) {
      setState(() => _err = '请先开始登录');
      return;
    }
    if (code.isEmpty) {
      setState(() => _err = '请粘贴 code 或回调链接');
      return;
    }
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final rep = await context.biuApi.postForm(
        'api/picsive/sys/setup/login_finish/',
        body: {'session_id': sessionId, 'code': code},
      );
      if (rep['code'] != 1) {
        throw Exception((rep['msg'] ?? 'failed').toString());
      }
      setState(() {
        _sessionId = null;
        _loginUrl = null;
        _codeCtrl.text = '';
      });
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('登录成功')));
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final rep = await context.biuApi.postForm(
        'api/picsive/sys/setup/token_clear/',
        body: {},
      );
      if (rep['code'] != 1) {
        throw Exception((rep['msg'] ?? 'failed').toString());
      }
      await _refresh();
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _updateToken() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final rep = await context.biuApi.postForm(
        'api/picsive/do/update_token/',
        body: {},
      );
      if (rep['code'] != 1) {
        throw Exception((rep['msg'] ?? 'failed').toString());
      }
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final updated = msg['updated'] == true;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(updated ? 'Token 已更新' : 'Token 未变化/更新失败')),
      );
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: const Text('登录向导'),
            actions: [
              IconButton(
                onPressed: _loading ? null : _refresh,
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
                    title: '操作失败',
                    subtitle: _err!,
                    color: Theme.of(context).colorScheme.errorContainer,
                  ),
                ],
                if (state != null) ...[
                  const SizedBox(height: 12),
                  StatusBanner(
                    icon: state.ready ? Icons.check_circle_outline : Icons.info_outline,
                    title: state.ready ? '已就绪' : '未就绪',
                    subtitle: [
                      'stage: ${state.stage}',
                      if (state.userId.isNotEmpty) 'user_id: ${state.userId}',
                      if (state.proxy.isNotEmpty) 'proxy: ${state.proxy}',
                      if (state.error.isNotEmpty) 'error: ${state.error}',
                    ].join('\n'),
                  ),
                ],
                const SizedBox(height: 12),
                SectionCard(
                  title: const Text('步骤 1：检查与登录'),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        onPressed: _loading ? null : _networkCheck,
                        child: const Text('检查网络'),
                      ),
                      FilledButton(
                        onPressed: _loading ? null : _beginLogin,
                        child: const Text('开始登录'),
                      ),
                      OutlinedButton(
                        onPressed: _loading ? null : _updateToken,
                        child: const Text('刷新 Token'),
                      ),
                      OutlinedButton(
                        onPressed: _loading ? null : _logout,
                        child: const Text('退出登录'),
                      ),
                    ],
                  ),
                ),
                if (_loginUrl != null && _loginUrl!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SectionCard(
                    title: const Text('登录链接'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(_loginUrl!),
                        const SizedBox(height: 10),
                        FilledButton.tonal(
                          onPressed: () => openUrl(_loginUrl!),
                          child: const Text('打开登录页面'),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SectionCard(
                  title: const Text('步骤 2：粘贴 code 并完成'),
                  child: Column(
                    children: [
                      TextField(
                        controller: _codeCtrl,
                        decoration: const InputDecoration(
                          labelText: '粘贴 code 或回调链接',
                        ),
                        minLines: 1,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _loading ? null : _finishLogin,
                          child: const Text('完成登录'),
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
