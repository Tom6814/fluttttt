import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:picsive_flutter/main.dart';
import '../widgets/lazy_network_image.dart';
import '../state/app_settings.dart';
import '../widgets/status_banner.dart';

class GalleryScreen extends StatefulWidget {
  final String title;
  final String apiPath;
  final Map<String, String> apiQuery;

  const GalleryScreen({
    super.key,
    required this.title,
    required this.apiPath,
    required this.apiQuery,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final List<Map<String, dynamic>> _items = [];
  // Selected item indices
  final Set<int> _selectedIndices = {};
  bool _isSelectionMode = false;

  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  
  // Bulk download state
  bool _bulkDownloading = false;
  bool _bulkCancel = false;
  int _bulkPages = 0;
  int _bulkQueued = 0;

  // For pagination
  dynamic _nextCursor; 

  @override
  void initState() {
    super.initState();
    _initCursor();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadMore();
    });
  }

  void _initCursor() {
    if (widget.apiPath.contains('idmarks')) {
      _nextCursor = widget.apiQuery['groupIndex'] ?? '0';
    } else {
      _nextCursor = int.tryParse(widget.apiQuery['groupIndex'] ?? '0') ?? 0;
    }
  }

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedIndices.clear();
    });
  }

  void _toggleSelection(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else {
        _selectedIndices.add(index);
      }
    });
  }

  void _selectAllCurrent() {
    setState(() {
      for (int i = 0; i < _items.length; i++) {
        _selectedIndices.add(i);
      }
    });
  }

  Future<void> _downloadSelected() async {
    if (_selectedIndices.isEmpty) return;
    final api = context.biuApi;
    
    final count = _selectedIndices.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('下载选中'),
        content: Text('确定要将选中的 $count 个作品加入下载队列吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('下载')),
        ],
      ),
    );

    if (confirm != true) return;
    if (!mounted) return;

    final items = <dynamic>[];
    for (final index in _selectedIndices) {
      if (index >= _items.length) continue;
      final item = _items[index];
      final id = item['id']?.toString();
      if (id == null || id.isEmpty) continue;

      final all = (item['all'] as Map?)?.cast<String, dynamic>();
      if (all == null) {
        items.add(id);
        continue;
      }
      final pageCount = all['page_count'] as int? ?? 1;
      final metaPages = all['meta_pages'] as List?;
      final bool isComplete = (pageCount == 1) || (metaPages != null && metaPages.isNotEmpty);
      items.add(isComplete ? item : id);
    }

    int queued = 0;
    int failed = 0;
    if (items.isNotEmpty) {
      try {
        final rep = await api.postForm(
          'api/picsive/do/dl_batch/',
          body: {
            'kt': widget.title,
            'items': jsonEncode(items),
          },
        );
        final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
        final rst = (msg['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
        queued = (rst['queued'] as num?)?.toInt() ?? 0;
        failed = (rst['failed'] as num?)?.toInt() ?? 0;
      } catch (e) {
        debugPrint('Failed to batch queue: $e');
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已加入下载队列 ($queued/$count)${failed > 0 ? '，失败 $failed' : ''}')),
    );
    setState(() {
      _isSelectionMode = false;
      _selectedIndices.clear();
    });
  }

  Future<void> _downloadMarksAll(String restrict) async {
    if (_bulkDownloading) return;
    final api = context.biuApi;
    setState(() {
      _bulkDownloading = true;
      _bulkCancel = false;
      _bulkPages = 0;
      _bulkQueued = 0;
    });

    try {
      var groupIndex = '0'; 
      const path = 'api/picsive/get/idmarks/';
      final query = {
        'userID': '',
        'restrict': restrict,
        'tmp': '0@0',
      };

      while (!_bulkCancel) {
        query['groupIndex'] = groupIndex;
        final rep = await api.getJson(path, query: query);
        final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
        final rst = (msg['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
        final data = (rst['data'] as List?) ?? const [];
        
        if (data.isEmpty) break;

        final items = <dynamic>[];
        for (final item in data) {
          if (_bulkCancel) break;
          final it = (item as Map?)?.cast<String, dynamic>();
          final id = it?['id']?.toString();
          if (id == null || id.isEmpty) continue;
          final all = (it?['all'] as Map?)?.cast<String, dynamic>();
          if (all == null) {
            items.add(id);
            continue;
          }
          final pageCount = all['page_count'] as int? ?? 1;
          final metaPages = all['meta_pages'] as List?;
          final bool isComplete = (pageCount == 1) || (metaPages != null && metaPages.isNotEmpty);
          items.add(isComplete ? it : id);
        }
        if (items.isNotEmpty) {
          try {
            final rep2 = await api.postForm(
              'api/picsive/do/dl_batch/',
              body: {
                'kt': widget.title,
                'items': jsonEncode(items),
              },
            );
            final msg2 = (rep2['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
            final rst2 = (msg2['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
            _bulkQueued += (rst2['queued'] as num?)?.toInt() ?? 0;
          } catch (e) {
            debugPrint('Failed to batch queue: $e');
          }
        }
        _bulkPages += 1;
        if (mounted) setState(() {});

        final args = (msg['args'] as Map?)?.cast<String, dynamic>() ?? const {};
        final ops = (args['ops'] as Map?)?.cast<String, dynamic>() ?? const {};
        final next = (ops['markNex'] ?? 'None').toString();
        
        if (next == 'None' || next.isEmpty) break;
        groupIndex = next;
      }
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_bulkCancel ? '已停止（已入队 $_bulkQueued）' : '已全部入队（$_bulkQueued）'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('全选下载失败: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _bulkDownloading = false;
          _bulkCancel = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final query = Map<String, String>.from(widget.apiQuery);
      
      if (widget.apiPath.contains('idmarks')) {
        query['groupIndex'] = _nextCursor.toString();
        // idmarks requires tmp to be updated? 
        // idmarks.py uses tmp for something? 
        // It seems idmarks.py ignores tmp for pagination logic, only uses groupIndex (markNex).
      } else {
        query['groupIndex'] = _nextCursor.toString();
      }

      final rep = await context.biuApi.getJson(widget.apiPath, query: query);
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final rst = (msg['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
      final data = (rst['data'] as List?) ?? const [];
      final args = (msg['args'] as Map?)?.cast<String, dynamic>() ?? const {};
      final ops = (args['ops'] as Map?)?.cast<String, dynamic>() ?? const {};

      if (data.isEmpty) {
        setState(() {
          _hasMore = false;
          _loading = false;
        });
        return;
      }

      // Update cursor for next page
      if (widget.apiPath.contains('idmarks')) {
        final markNex = ops['markNex']?.toString();
        if (markNex == null || markNex == 'None') {
          _hasMore = false;
        } else {
          _nextCursor = markNex;
        }
      } else {
        _nextCursor = (_nextCursor as int) + 1;
        // Simple heuristic: if data length is small, maybe no more pages?
        // But some pages might be small.
      }

      setState(() {
        _items.addAll(data.map((e) => (e as Map).cast<String, dynamic>()));
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _getProxyUrl(String url) {
    return context.biuApi.getProxyUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    // Only show bulk download for marks
    final isMarks = widget.apiPath.contains('idmarks');
    final restrict = widget.apiQuery['restrict'];
    final display = context.appSettings.galleryDisplayMode;
    
    return Scaffold(
      body: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification scrollInfo) {
          if (!_loading && _hasMore && context.appSettings.galleryAutoLoadMore &&
              scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 500) {
            _loadMore();
          }
          return false;
        },
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              title: Text(_bulkDownloading
                  ? '下载中... P$_bulkPages · $_bulkQueued'
                  : (_isSelectionMode ? '已选择 ${_selectedIndices.length} 项' : widget.title)),
              pinned: true,
              floating: true,
              leading: _isSelectionMode
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: _toggleSelectionMode,
                    )
                  : const BackButton(),
              actions: [
                if (_bulkDownloading)
                  IconButton(
                    icon: const Icon(Icons.stop_circle_outlined),
                    tooltip: '停止下载',
                    onPressed: () => setState(() => _bulkCancel = true),
                  )
                else if (_isSelectionMode) ...[
                  IconButton(
                    icon: const Icon(Icons.select_all),
                    tooltip: '全选当前页',
                    onPressed: _selectAllCurrent,
                  ),
                  IconButton(
                    icon: const Icon(Icons.download),
                    tooltip: '下载选中',
                    onPressed: _selectedIndices.isEmpty ? null : _downloadSelected,
                  ),
                ] else ...[
                  IconButton(
                    icon: const Icon(Icons.checklist),
                    tooltip: '多选模式',
                    onPressed: _toggleSelectionMode,
                  ),
                  if (isMarks && restrict != null)
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'download_all') {
                          showDialog(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: const Text('全选下载'),
                              content: Text('确定要将“${widget.title}”的所有分页作品加入下载队列吗？\n(可能会花费较长时间)'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
                                FilledButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    _downloadMarksAll(restrict);
                                  },
                                  child: const Text('开始下载'),
                                ),
                              ],
                            ),
                          );
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'download_all',
                          child: Text('下载所有分页（全量）'),
                        ),
                      ],
                    ),
                ],
              ],
              bottom: _bulkDownloading
                  ? const PreferredSize(
                      preferredSize: Size.fromHeight(4),
                      child: LinearProgressIndicator(),
                    )
                  : null,
            ),
            if (_items.isEmpty && _loading)
              const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
            else if (_items.isEmpty && _error != null)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StatusBanner(
                        icon: Icons.error_outline,
                        title: '加载失败',
                        subtitle: _error ?? '',
                        color: Theme.of(context).colorScheme.errorContainer,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _loadMore,
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                ),
              )
            else
              _buildContentSliver(display),
          ],
        ),
      ),
    );
  }

  Widget _buildLoader() {
    final auto = context.appSettings.galleryAutoLoadMore;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: _error != null
            ? IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadMore,
              )
            : _loading
                ? const CircularProgressIndicator()
                : auto
                    ? const CircularProgressIndicator()
                    : FilledButton(
                        onPressed: _loadMore,
                        child: const Text('加载更多'),
                      ),
      ),
    );
  }

  Widget _buildContentSliver(GalleryDisplayMode mode) {
    switch (mode) {
      case GalleryDisplayMode.grid:
        return SliverPadding(
          padding: const EdgeInsets.all(8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.75,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index == _items.length) return _buildLoader();
                return _buildItemCard(_items[index], index);
              },
              childCount: _items.length + (_hasMore ? 1 : 0),
            ),
          ),
        );
      case GalleryDisplayMode.list:
        return SliverPadding(
          padding: const EdgeInsets.all(8),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index == _items.length) return _buildLoader();
                return _buildListRow(_items[index], index);
              },
              childCount: _items.length + (_hasMore ? 1 : 0),
            ),
          ),
        );
      case GalleryDisplayMode.large:
        return SliverPadding(
          padding: const EdgeInsets.all(8),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index == _items.length) return _buildLoader();
                return _buildLargeCard(_items[index], index);
              },
              childCount: _items.length + (_hasMore ? 1 : 0),
            ),
          ),
        );
    }
  }

  String _pickImageUrl(Map<String, dynamic> item) {
    if (item.containsKey('title')) {
      final urls = (item['image_urls'] as Map?) ?? const {};
      final order = context.appSettings.imageQualityPriority;
      for (final q in order) {
        final k = _pixivKeyForQuality(q);
        final u = urls[k]?.toString();
        if (u != null && u.isNotEmpty) return u;
      }
      final u = (urls['medium'] ?? urls['large'] ?? urls['square_medium'] ?? urls['small'])?.toString();
      return u ?? '';
    }
    if (item.containsKey('name')) {
      final urls = (item['profile_image_urls'] as Map?) ?? const {};
      final u = (urls['medium'] ?? urls['small'])?.toString();
      return u ?? '';
    }
    return '';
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

  Widget _buildCoverImage(String url) {
    return LazyNetworkImage(
      url: url.isEmpty ? '' : _getProxyUrl(url),
      fit: BoxFit.cover,
      cacheWidth: 400,
    );
  }

  void _openDetail(Map<String, dynamic> item) {
    final isWork = item.containsKey('title');
    if (!isWork) return;
    final workId = item['id']?.toString();
    if (workId == null || workId.isEmpty) return;
    Navigator.of(context).pushNamed('/work', arguments: {
      'workId': workId,
      'title': item['title']?.toString(),
      'item': item,
    });
  }

  Widget _buildItemCard(Map<String, dynamic> item, int index) {
    String imageUrl = '';
    String title = '';
    String subtitle = '';
    
    // Check if it's a work or user
    if (item.containsKey('title')) {
      // Work
      imageUrl = _pickImageUrl(item);
      title = item['title']?.toString() ?? '';
      final author = (item['author'] as Map?)?['name']?.toString() ?? '';
      subtitle = author;
    } else if (item.containsKey('name')) {
      // User (from idfollowing)
      imageUrl = _pickImageUrl(item);
      title = item['name']?.toString() ?? '';
      subtitle = 'ID: ${item['id']}';
    }
    
    final isSelected = _selectedIndices.contains(index);

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: InkWell(
        onTap: () {
          if (_isSelectionMode) {
            _toggleSelection(index);
          } else {
            _openDetail(item);
          }
        },
        onLongPress: () {
          if (!_isSelectionMode) {
            _toggleSelectionMode();
            _toggleSelection(index);
          }
        },
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildCoverImage(imageUrl),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (_isSelectionMode)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Theme.of(context).colorScheme.primary
                        : Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      isSelected ? Icons.check : Icons.circle_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildListRow(Map<String, dynamic> item, int index) {
    String imageUrl = '';
    String title = '';
    String subtitle = '';

    if (item.containsKey('title')) {
      imageUrl = _pickImageUrl(item);
      title = item['title']?.toString() ?? '';
      final author = (item['author'] as Map?)?['name']?.toString() ?? '';
      subtitle = author;
    } else if (item.containsKey('name')) {
      imageUrl = _pickImageUrl(item);
      title = item['name']?.toString() ?? '';
      subtitle = 'ID: ${item['id']}';
    }

    final isSelected = _selectedIndices.contains(index);

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: InkWell(
        onTap: () {
          if (_isSelectionMode) {
            _toggleSelection(index);
          } else {
            _openDetail(item);
          }
        },
        onLongPress: () {
          if (!_isSelectionMode) {
            _toggleSelectionMode();
            _toggleSelection(index);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: LazyNetworkImage(
                    url: imageUrl.isEmpty ? '' : _getProxyUrl(imageUrl),
                    fit: BoxFit.cover,
                    cacheWidth: 240,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              if (_isSelectionMode)
                Icon(
                  isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLargeCard(Map<String, dynamic> item, int index) {
    String imageUrl = '';
    String title = '';
    String subtitle = '';

    if (item.containsKey('title')) {
      final urls = (item['image_urls'] as Map?) ?? const {};
      imageUrl = (urls['medium'] ?? urls['large'] ?? urls['square_medium'] ?? urls['small'])?.toString() ?? '';
      title = item['title']?.toString() ?? '';
      final author = (item['author'] as Map?)?['name']?.toString() ?? '';
      subtitle = author;
    } else if (item.containsKey('name')) {
      imageUrl = _pickImageUrl(item);
      title = item['name']?.toString() ?? '';
      subtitle = 'ID: ${item['id']}';
    }

    final isSelected = _selectedIndices.contains(index);

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: InkWell(
        onTap: () {
          if (_isSelectionMode) {
            _toggleSelection(index);
          } else {
            _openDetail(item);
          }
        },
        onLongPress: () {
          if (!_isSelectionMode) {
            _toggleSelectionMode();
            _toggleSelection(index);
          }
        },
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: LazyNetworkImage(
                    url: imageUrl.isEmpty ? '' : _getProxyUrl(imageUrl),
                    fit: BoxFit.cover,
                    cacheWidth: 1200,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (_isSelectionMode)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected ? Theme.of(context).colorScheme.primary : Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    isSelected ? Icons.check : Icons.circle_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
