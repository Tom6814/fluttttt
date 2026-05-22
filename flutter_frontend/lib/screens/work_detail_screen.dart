import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../main.dart';
import '../utils/open_url.dart';
import '../state/app_settings.dart';
import '../widgets/html_text.dart';
import '../widgets/lazy_network_image.dart';
import 'fullscreen_image_screen.dart';
import '../widgets/section_card.dart';
import '../widgets/status_banner.dart';

class WorkDetailScreen extends StatefulWidget {
  final String workId;
  final String? initialTitle;
  final Map<String, dynamic>? initialItem;

  const WorkDetailScreen({
    super.key,
    required this.workId,
    this.initialTitle,
    this.initialItem,
  });

  @override
  State<WorkDetailScreen> createState() => _WorkDetailScreenState();
}

class _WorkDetailScreenState extends State<WorkDetailScreen> {
  bool _loading = false;
  String? _error;

  List<Map<String, dynamic>> _pages = const [];
  List<Map<String, dynamic>> _related = const [];
  List<Map<String, dynamic>> _comments = const [];
  bool _bookmarkBusy = false;
  bool _followBusy = false;
  bool? _bookmarkOverride;
  DateTime? _bookmarkOverrideUntil;
  bool? _followOverride;
  DateTime? _followOverrideUntil;

  String _getProxyUrl(String url) {
    return context.biuApi.getProxyUrl(url);
  }

  String _pixivKeyForQuality(ImageQuality q) {
    switch (q) {
      case ImageQuality.small:
        return 'square_medium';
      case ImageQuality.medium:
        return 'medium';
      case ImageQuality.large:
        return 'large';
    }
  }

  String _pickCoverUrl(Map<String, dynamic> item) {
    final urls = (item['image_urls'] as Map?) ?? const {};
    final order = context.appSettings.imageQualityPriority;
    for (final q in order) {
      final u = urls[_pixivKeyForQuality(q)]?.toString();
      if (u != null && u.isNotEmpty) return u;
    }
    return (urls['medium'] ?? urls['large'] ?? urls['square_medium'] ?? urls['small'])?.toString() ?? '';
  }

  double _ratioFromAll(Map<String, dynamic> all) {
    final w = (all['width'] as num?)?.toDouble();
    final h = (all['height'] as num?)?.toDouble();
    if (w == null || h == null || w <= 0 || h <= 0) return 1;
    return w / h;
  }

  Map<String, dynamic>? _dlPayloadFromAll(Map<String, dynamic> all) {
    final id = all['id'];
    final type = all['type'];
    final title = all['title'];
    final createDate = all['create_date'];
    final user = all['user'];
    final metaSinglePage = all['meta_single_page'];
    final metaPages = all['meta_pages'];
    if (id == null || type == null || title == null || user == null) return null;
    return {
      'id': id,
      'type': type,
      'title': title,
      'create_date': createDate,
      'user': user,
      'meta_single_page': metaSinglePage,
      'meta_pages': metaPages,
    };
  }

  Future<void> _refresh() async {
    if (_loading) return;
    final api = context.biuApi;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rep = await api.getJson('api/picsive/get/onework/', query: {'workID': widget.workId});
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final rst = (msg['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
      final data = (rst['data'] as List?) ?? const [];
      var pages = data.map((e) => (e as Map).cast<String, dynamic>()).toList();
      final now = DateTime.now();
      if (_bookmarkOverride != null && _bookmarkOverrideUntil != null && now.isBefore(_bookmarkOverrideUntil!)) {
        pages = pages.map((e) => {...e, 'is_bookmarked': _bookmarkOverride}).toList();
      } else {
        _bookmarkOverride = null;
        _bookmarkOverrideUntil = null;
      }
      if (_followOverride != null && _followOverrideUntil != null && now.isBefore(_followOverrideUntil!)) {
        pages = pages
            .map((e) {
              final author = (e['author'] as Map?)?.cast<String, dynamic>();
              if (author == null) return e;
              return {
                ...e,
                'author': {
                  ...author,
                  'is_followed': _followOverride,
                },
              };
            })
            .toList();
      } else {
        _followOverride = null;
        _followOverrideUntil = null;
      }

      if (!mounted) return;
      setState(() {
        _pages = pages;
      });
      unawaited(_prefetchDetailImages());
      unawaited(_fetchRelated());
      unawaited(_fetchComments());
    } catch (e) {
      if (!mounted) return;
      final msg = e is TimeoutException ? '请求超时，请稍后重试' : e.toString();
      setState(() {
        _error = msg;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _fetchRelated() async {
    final api = context.biuApi;
    try {
      final r2 = await api.getJson('api/picsive/get/related/', query: {'workID': widget.workId});
      final m2 = (r2['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final rs2 = (m2['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
      final d2 = (rs2['data'] as List?) ?? const [];
      final related = d2.map((e) => (e as Map).cast<String, dynamic>()).toList();
      if (!mounted) return;
      setState(() {
        _related = related;
      });
    } catch (_) {}
  }

  Future<void> _fetchComments() async {
    final api = context.biuApi;
    try {
      final r3 = await api.getJson('api/picsive/get/comments/', query: {'workID': widget.workId});
      final m3 = (r3['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final rs3 = (m3['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
      final d3 = (rs3['data'] as List?) ?? const [];
      final comments = d3.map((e) => (e as Map).cast<String, dynamic>()).toList();
      if (!mounted) return;
      setState(() {
        _comments = comments;
      });
    } catch (_) {}
  }

  Future<void> _download() async {
    final api = context.biuApi;
    final first = _pages.isNotEmpty ? _pages.first : null;
    final all = (first?['all'] as Map?)?.cast<String, dynamic>();
    final payload = all == null ? null : _dlPayloadFromAll(all);
    try {
      final rep = await api.postForm(
        'api/picsive/do/dl/',
        body: {
          'kt': (widget.initialTitle ?? '').isEmpty ? '详情@${widget.workId}' : widget.initialTitle!,
          'workID': widget.workId,
          'data': payload == null ? 'none' : jsonEncode(payload),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(rep['code'] == 1 ? '已加入下载队列' : '下载失败')),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is TimeoutException ? '请求超时，请稍后重试' : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _toggleBookmark(bool willBookmark) async {
    if (_bookmarkBusy) return;
    final api = context.biuApi;
    setState(() => _bookmarkBusy = true);
    _bookmarkOverride = willBookmark;
    _bookmarkOverrideUntil = DateTime.now().add(const Duration(seconds: 12));
    _setBookmarkState(willBookmark);
    try {
      final rep = await api.getJson(
        willBookmark ? 'api/picsive/do/mark/' : 'api/picsive/do/unmark/',
        query: willBookmark
            ? {'workID': widget.workId, 'publicity': 'public'}
            : {'workID': widget.workId},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(rep['code'] == 1 ? (willBookmark ? '已收藏' : '已取消收藏') : '操作失败')),
      );
      if (rep['code'] != 1) {
        _setBookmarkState(!willBookmark);
        _bookmarkOverride = null;
        _bookmarkOverrideUntil = null;
      } else {
        unawaited(_refresh());
      }
    } catch (e) {
      if (!mounted) return;
      _setBookmarkState(!willBookmark);
      _bookmarkOverride = null;
      _bookmarkOverrideUntil = null;
      final msg = e is TimeoutException ? '请求超时，请稍后重试' : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _bookmarkBusy = false);
    }
  }

  Future<void> _toggleFollow(String userId, bool willFollow) async {
    if (_followBusy) return;
    final api = context.biuApi;
    setState(() => _followBusy = true);
    _followOverride = willFollow;
    _followOverrideUntil = DateTime.now().add(const Duration(seconds: 12));
    _setFollowState(willFollow);
    try {
      final rep = await api.getJson(
        willFollow ? 'api/picsive/do/follow/' : 'api/picsive/do/unfollow/',
        query: willFollow ? {'userID': userId, 'publicity': 'public'} : {'userID': userId},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(rep['code'] == 1 ? (willFollow ? '已关注' : '已取关') : '操作失败')),
      );
      if (rep['code'] != 1) {
        _setFollowState(!willFollow);
        _followOverride = null;
        _followOverrideUntil = null;
      } else {
        unawaited(_refresh());
      }
    } catch (e) {
      if (!mounted) return;
      _setFollowState(!willFollow);
      _followOverride = null;
      _followOverrideUntil = null;
      final msg = e is TimeoutException ? '请求超时，请稍后重试' : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _seedFromInitialItem();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  void _seedFromInitialItem() {
    final it = widget.initialItem;
    if (it == null) return;
    final all = (it['all'] as Map?)?.cast<String, dynamic>();
    if (all == null) {
      _pages = [it];
      return;
    }
    final metaPages = all['meta_pages'];
    if (metaPages is List && metaPages.isNotEmpty) {
      final pages = <Map<String, dynamic>>[];
      for (int i = 0; i < metaPages.length; i++) {
        final p = metaPages[i];
        if (p is! Map) continue;
        final urls = (p['image_urls'] as Map?) ?? const {};
        final page = Map<String, dynamic>.from(it);
        page['image_urls'] = {
          'small': urls['square_medium']?.toString() ?? '',
          'medium': urls['medium']?.toString() ?? '',
          'large': urls['large']?.toString() ?? '',
        };
        if (i > 0) {
          page['title'] = '~$i';
        }
        pages.add(page);
      }
      if (pages.isNotEmpty) {
        _pages = pages;
        return;
      }
    }
    _pages = [it];
  }

  void _setBookmarkState(bool v) {
    if (!mounted) return;
    setState(() {
      _pages = _pages
          .map((e) => {
                ...e,
                'is_bookmarked': v,
              })
          .toList();
    });
  }

  void _setFollowState(bool v) {
    if (!mounted) return;
    setState(() {
      _pages = _pages
          .map((e) {
            final author = (e['author'] as Map?)?.cast<String, dynamic>();
            if (author == null) return e;
            return {
              ...e,
              'author': {
                ...author,
                'is_followed': v,
              },
            };
          })
          .toList();
    });
  }

  String _originalUrlForPage(Map<String, dynamic> page, int index) {
    final all = (page['all'] as Map?)?.cast<String, dynamic>();
    if (all != null) {
      final metaPages = all['meta_pages'];
      if (metaPages is List && index >= 0 && index < metaPages.length) {
        final mp = metaPages[index];
        if (mp is Map) {
          final urls = (mp['image_urls'] as Map?) ?? const {};
          final u = urls['original']?.toString();
          if (u != null && u.isNotEmpty) return u;
        }
      }
      final msp = (all['meta_single_page'] as Map?) ?? const {};
      final u0 = msp['original_image_url']?.toString();
      if (u0 != null && u0.isNotEmpty) return u0;
    }
    final urls = (page['image_urls'] as Map?) ?? const {};
    return (urls['large'] ?? urls['medium'] ?? urls['square_medium'] ?? urls['small'])?.toString() ?? '';
  }

  String _previewUrlForPage(Map<String, dynamic> page) {
    final urls = (page['image_urls'] as Map?) ?? const {};
    final q = context.appSettings.detailDefaultQuality;
    final u = urls[_pixivKeyForQuality(q)]?.toString();
    if (u != null && u.isNotEmpty) return u;
    return _pickCoverUrl(page);
  }

  String _displayUrlForPage(Map<String, dynamic> page, int index) {
    final policy = context.appSettings.detailImagePolicy;
    if (policy == DetailImagePolicy.originalDirect) {
      return _originalUrlForPage(page, index);
    }
    return _previewUrlForPage(page);
  }

  Future<void> _prefetchDetailImages() async {
    if (!mounted) return;
    final n = context.appSettings.detailPrefetchCount;
    if (n <= 0) return;
    final list = _pages;
    if (list.isEmpty) return;
    final cfg = createLocalImageConfiguration(context);
    final max = (n + 1).clamp(0, list.length);
    for (int i = 0; i < max; i++) {
      final page = list[i];
      final u = _displayUrlForPage(page, i);
      if (u.isEmpty) continue;
      try {
        await precacheImage(NetworkImage(_getProxyUrl(u)), context, size: cfg.size);
      } catch (_) {}
    }
  }

  void _openFullscreen(Map<String, dynamic> page, int index, String title) {
    final orig = _originalUrlForPage(page, index);
    if (orig.isEmpty) return;
    final all = (page['all'] as Map?)?.cast<String, dynamic>();
    final w = (all?['width'] as num?)?.toInt();
    final h = (all?['height'] as num?)?.toInt();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullscreenImageScreen(
          url: _getProxyUrl(orig),
          title: title,
          width: w,
          height: h,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final first = _pages.isNotEmpty ? _pages.first : null;
    final all = (first?['all'] as Map?)?.cast<String, dynamic>();
    final author = (first?['author'] as Map?)?.cast<String, dynamic>();
    final isBookmarked = first?['is_bookmarked'] == true;
    final authorId = author?['id']?.toString();
    final authorName = author?['name']?.toString() ?? '';
    final isFollowed = author?['is_followed'] == true;
    final tags = (first?['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [];
    final caption = first?['caption']?.toString() ?? '';
    final views = first?['total_viewed']?.toString() ?? '';
    final bookmarks = first?['total_bookmarked']?.toString() ?? '';

    final title = (first?['title']?.toString() ?? widget.initialTitle ?? '').trim();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: Text(title.isEmpty ? '作品详情' : title),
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
                  if (_error != null) ...[
                    StatusBanner(
                      icon: Icons.error_outline,
                      title: '加载失败',
                      subtitle: _error!,
                      color: Theme.of(context).colorScheme.errorContainer,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_loading && _pages.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 60),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    if (_pages.isNotEmpty)
                      SectionCard(
                        title: const Text('操作'),
                        trailing: IconButton(
                          onPressed: () => openUrl('https://www.pixiv.net/artworks/${widget.workId}'),
                          icon: const Icon(Icons.open_in_new),
                          tooltip: '在 Pixiv 打开',
                        ),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: _download,
                              icon: const Icon(Icons.download),
                              label: const Text('下载'),
                            ),
                            FilledButton.icon(
                              onPressed: _bookmarkBusy ? null : () => _toggleBookmark(!isBookmarked),
                              icon: _bookmarkBusy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : Icon(isBookmarked ? Icons.favorite : Icons.favorite_border),
                              label: Text(isBookmarked ? '取消收藏' : '收藏'),
                            ),
                            if (authorId != null && authorId.isNotEmpty)
                              FilledButton.icon(
                                onPressed: _followBusy ? null : () => _toggleFollow(authorId, !isFollowed),
                                icon: _followBusy
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : Icon(isFollowed ? Icons.person_remove : Icons.person_add),
                                label: Text(isFollowed ? '取消关注' : '关注作者'),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (_pages.isNotEmpty && all != null)
                      Text('共 ${_pages.length} 页', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 10),
                    for (int i = 0; i < _pages.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final page = _pages[i];
                          final displayUrl = _displayUrlForPage(page, i);
                          final all2 = (page['all'] as Map?)?.cast<String, dynamic>() ?? all;
                          final ratio = all2 == null ? 1.0 : _ratioFromAll(all2);
                          final label = _pages.length > 1 ? '第 ${i + 1}/${_pages.length} 页' : '预览';
                          final cacheW =
                              context.appSettings.detailImagePolicy == DetailImagePolicy.originalDirect ? null : 1200;
                          return _PageImageCard(
                            label: label,
                            imageUrl: displayUrl.isEmpty ? '' : _getProxyUrl(displayUrl),
                            aspectRatio: ratio,
                            cacheWidth: cacheW,
                            onTap: () => _openFullscreen(page, i, label),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (authorName.isNotEmpty || views.isNotEmpty || bookmarks.isNotEmpty) ...[
                      SectionCard(
                        title: const Text('信息'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (authorName.isNotEmpty)
                              Text('作者：$authorName', style: Theme.of(context).textTheme.titleSmall),
                            if (views.isNotEmpty || bookmarks.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('浏览 $views · 收藏 $bookmarks', style: Theme.of(context).textTheme.bodySmall),
                            ],
                            if (tags.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: tags.take(40).map((t) => Chip(label: Text(t))).toList(),
                              ),
                            ],
                            if (caption.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              HtmlText(html: caption),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (_related.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SectionCard(
                        title: const Text('相关作品'),
                        child: SizedBox(
                          height: 220,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _related.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (context, idx) {
                              final it = _related[idx];
                              final cover = _pickCoverUrl(it);
                              final t = it['title']?.toString() ?? '';
                              final id = it['id']?.toString() ?? '';
                              return SizedBox(
                                width: 160,
                                child: Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: id.isEmpty
                                        ? null
                                        : () => Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => WorkDetailScreen(
                                                  workId: id,
                                                  initialTitle: t,
                                                  initialItem: it,
                                                ),
                                              ),
                                            ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: LazyNetworkImage(
                                            url: cover.isEmpty ? '' : _getProxyUrl(cover),
                                            fit: BoxFit.cover,
                                            cacheWidth: 400,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: Text(
                                            t,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                    if (_comments.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SectionCard(
                        title: const Text('评论'),
                        child: Column(
                          children: [
                            for (final c in _comments.take(30)) ...[
                              Card(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ((c['user'] as Map?)?['name'] ?? '').toString(),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 6),
                                      Text((c['comment'] ?? '').toString()),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageImageCard extends StatelessWidget {
  final String label;
  final String imageUrl;
  final double aspectRatio;
  final int? cacheWidth;
  final VoidCallback onTap;

  const _PageImageCard({
    required this.label,
    required this.imageUrl,
    required this.aspectRatio,
    required this.cacheWidth,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = aspectRatio <= 0 ? 1.0 : aspectRatio;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          AspectRatio(
            aspectRatio: ratio,
            child: InkWell(
              onTap: onTap,
              child: LazyNetworkImage(
                url: imageUrl,
                fit: BoxFit.contain,
                cacheWidth: cacheWidth,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
