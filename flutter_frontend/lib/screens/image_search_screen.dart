import 'dart:convert';

import 'package:flutter/material.dart';

import '../main.dart';
import '../utils/open_url.dart';
import '../widgets/section_card.dart';
import '../widgets/status_banner.dart';

class ImageSearchScreen extends StatefulWidget {
  const ImageSearchScreen({super.key});

  @override
  State<ImageSearchScreen> createState() => _ImageSearchScreenState();
}

class _ImageSearchScreenState extends State<ImageSearchScreen> {
  final _urlCtrl = TextEditingController();
  bool _loading = false;
  String? _err;
  List<Map<String, dynamic>> _results = const [];

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _loading = true;
      _err = null;
      _results = const [];
    });
    try {
      final rep = await context.biuApi.getJson(
        'api/picsive/search/images/',
        query: {'url': url},
      );
      if (rep['code'] != 1) throw Exception((rep['msg'] ?? 'failed').toString());
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final rst = (msg['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
      final results = (rst['results'] as List?) ?? const [];
      setState(() {
        _results =
            results.map((e) => (e as Map).cast<String, dynamic>()).toList();
      });
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverAppBar.large(
          title: Text('图片搜索'),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (_loading) const LinearProgressIndicator(),
              const SizedBox(height: 12),
              SectionCard(
                title: const Text('输入'),
                child: Column(
                  children: [
                    TextField(
                      controller: _urlCtrl,
                      decoration: const InputDecoration(
                        labelText: '图片 URL',
                      ),
                      minLines: 1,
                      maxLines: 3,
                      onSubmitted: (_) => _search(),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _loading ? null : _search,
                        child: const Text('搜索'),
                      ),
                    ),
                  ],
                ),
              ),
              if (_err != null) ...[
                const SizedBox(height: 12),
                StatusBanner(
                  icon: Icons.error_outline,
                  title: '搜索失败',
                  subtitle: _err!,
                  color: Theme.of(context).colorScheme.errorContainer,
                ),
              ],
              if (_results.isNotEmpty) ...[
                const SizedBox(height: 12),
                SectionCard(
                  title: Text('结果（${_results.length}）'),
                  child: Column(
                    children: _results.map((r) {
                      final header = (r['header'] as Map?)?.cast<String, dynamic>() ?? const {};
                      final data = (r['data'] as Map?)?.cast<String, dynamic>() ?? const {};
                      final sim = (header['similarity'] ?? '').toString();
                      final title = (data['title'] ?? data['eng_name'] ?? '').toString();
                      final extUrls = (data['ext_urls'] as List?)?.map((e) => e.toString()).toList() ?? const [];
                      return Card(
                        child: ListTile(
                          title: Text(title.isEmpty ? '(无标题)' : title),
                          subtitle: Text('相似度：$sim'),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'raw') {
                                showDialog(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('原始数据'),
                                    content: SingleChildScrollView(
                                      child: Text(const JsonEncoder.withIndent('  ').convert(r)),
                                    ),
                                  ),
                                );
                              } else {
                                final idx = int.tryParse(v) ?? -1;
                                if (idx >= 0 && idx < extUrls.length) openUrl(extUrls[idx]);
                              }
                            },
                            itemBuilder: (_) {
                              final items = <PopupMenuEntry<String>>[];
                              for (var i = 0; i < extUrls.length; i++) {
                                items.add(PopupMenuItem(value: '$i', child: Text('打开链接 ${i + 1}')));
                              }
                              items.add(const PopupMenuDivider());
                              items.add(const PopupMenuItem(value: 'raw', child: Text('查看原始数据')));
                              return items;
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}
