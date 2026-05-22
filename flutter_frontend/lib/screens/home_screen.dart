import 'package:flutter/material.dart';

import '../main.dart';
import '../models/biu_state.dart';
import '../widgets/status_banner.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchCtrl = TextEditingController();
  final bool _loading = false;
  BiuState? _state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshState();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshState() async {
    try {
      final rep = await context.biuApi.getJson('api/picsive/sys/state/');
      setState(() {
        _state = BiuState.fromApi(rep);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openGallery(String title, String path, Map<String, String> query) async {
    Navigator.of(context).pushNamed('/gallery', arguments: {
      'title': title,
      'apiPath': path,
      'apiQuery': query,
    });
  }

  Future<void> _searchWorks() async {
    final keyword = _searchCtrl.text.trim();
    if (keyword.isEmpty) return;
    
    _openGallery('搜索：$keyword', 'api/picsive/search/works/', {
      'kt': keyword,
      'mode': 'tag',
      'isSort': '0',
      'totalPage': '1',
      'groupIndex': '0',
      'isCache': '1',
      'isAiWork': '1',
    });
  }

  Future<void> _loadRank(String mode) async {
    _openGallery('排行榜：$mode', 'api/picsive/get/rank/', {
      'mode': mode,
      'date': '0',
      'totalPage': '1',
      'groupIndex': '0',
    });
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildListTileCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: onTap,
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final isDesktop = MediaQuery.of(context).size.width > 600;

    return CustomScrollView(
      slivers: [
        SliverAppBar.large(
          title: const Text('发现与探索'),
          actions: [
            IconButton(
              onPressed: _refreshState,
              icon: const Icon(Icons.refresh),
              tooltip: '刷新状态',
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pushNamed('/setup'),
              icon: const Icon(Icons.login),
              tooltip: '登录向导',
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (state != null && !state.ready)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: StatusBanner(
                    icon: Icons.warning_amber,
                    title: '未就绪',
                    subtitle: state.error.isNotEmpty ? state.error : '请先完成登录',
                    color: Theme.of(context).colorScheme.errorContainer,
                    action: FilledButton(
                      onPressed: () => Navigator.of(context).pushNamed('/setup'),
                      child: const Text('去登录'),
                    ),
                  ),
                ),

              // Search Section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: '搜索作品（Tag）',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: _loading ? null : _searchWorks,
                    ),
                  ),
                  onSubmitted: (_) => _searchWorks(),
                ),
              ),

              _buildSectionHeader('排行榜', Icons.leaderboard_outlined),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(label: const Text('日榜'), onPressed: _loading ? null : () => _loadRank('day')),
                    ActionChip(label: const Text('周榜'), onPressed: _loading ? null : () => _loadRank('week')),
                    ActionChip(label: const Text('月榜'), onPressed: _loading ? null : () => _loadRank('month')),
                    ActionChip(label: const Text('男性向'), onPressed: _loading ? null : () => _loadRank('day_male')),
                    ActionChip(label: const Text('女性向'), onPressed: _loading ? null : () => _loadRank('day_female')),
                    ActionChip(
                      label: const Text('R18日榜'),
                      onPressed: _loading ? null : () => _loadRank('day_r18'),
                      backgroundColor: Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.5),
                    ),
                    ActionChip(
                      label: const Text('R18周榜'),
                      onPressed: _loading ? null : () => _loadRank('week_r18'),
                      backgroundColor: Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ),

              if (isDesktop) ...[
                // Split view for desktop
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            _buildSectionHeader('我的 Pixiv', Icons.person_outline),
                            _buildListTileCard(
                              icon: Icons.favorite_border,
                              title: '公开收藏',
                              subtitle: '查看列表',
                              onTap: _loading ? null : () => _openGallery('我的收藏（公开）', 'api/picsive/get/idmarks/', {'restrict': 'public', 'groupIndex': '0', 'tmp': '0@0'}),
                            ),
                            _buildListTileCard(
                              icon: Icons.lock_outline,
                              title: '隐藏收藏',
                              subtitle: '查看列表',
                              onTap: _loading ? null : () => _openGallery('我的收藏（隐藏）', 'api/picsive/get/idmarks/', {'restrict': 'private', 'groupIndex': '0', 'tmp': '0@0'}),
                            ),
                            _buildListTileCard(
                              icon: Icons.people_outline,
                              title: '公开关注',
                              subtitle: '查看画师列表',
                              onTap: _loading ? null : () => _openGallery('我的关注（公开）', 'api/picsive/get/idfollowing/', {'restrict': 'public', 'totalPage': '1', 'groupIndex': '0'}),
                            ),
                            _buildListTileCard(
                              icon: Icons.people_alt_outlined,
                              title: '隐藏关注',
                              subtitle: '查看画师列表',
                              onTap: _loading ? null : () => _openGallery('我的关注（隐藏）', 'api/picsive/get/idfollowing/', {'restrict': 'private', 'totalPage': '1', 'groupIndex': '0'}),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            _buildSectionHeader('发现', Icons.explore_outlined),
                            _buildListTileCard(
                              icon: Icons.new_releases_outlined,
                              title: '关注者新作',
                              subtitle: '公开',
                              onTap: _loading ? null : () => _openGallery('关注的新作（公开）', 'api/picsive/get/newtome/', {'restrict': 'public', 'totalPage': '1', 'groupIndex': '0'}),
                            ),
                            _buildListTileCard(
                              icon: Icons.recommend_outlined,
                              title: '推荐作品',
                              subtitle: '插画',
                              onTap: _loading ? null : () => _openGallery('推荐（插画）', 'api/picsive/get/recommend/', {'type': 'illust', 'totalPage': '1', 'groupIndex': '0'}),
                            ),
                            _buildListTileCard(
                              icon: Icons.book_outlined,
                              title: '推荐作品',
                              subtitle: '漫画',
                              onTap: _loading ? null : () => _openGallery('推荐（漫画）', 'api/picsive/get/recommend/', {'type': 'manga', 'totalPage': '1', 'groupIndex': '0'}),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Sequential for mobile
                _buildSectionHeader('我的 Pixiv', Icons.person_outline),
                _buildListTileCard(
                  icon: Icons.favorite_border,
                  title: '公开收藏',
                  subtitle: '查看列表',
                  onTap: _loading ? null : () => _openGallery('我的收藏（公开）', 'api/picsive/get/idmarks/', {'restrict': 'public', 'groupIndex': '0', 'tmp': '0@0'}),
                ),
                _buildListTileCard(
                  icon: Icons.lock_outline,
                  title: '隐藏收藏',
                  subtitle: '查看列表',
                  onTap: _loading ? null : () => _openGallery('我的收藏（隐藏）', 'api/picsive/get/idmarks/', {'restrict': 'private', 'groupIndex': '0', 'tmp': '0@0'}),
                ),
                _buildListTileCard(
                  icon: Icons.people_outline,
                  title: '公开关注',
                  subtitle: '查看画师列表',
                  onTap: _loading ? null : () => _openGallery('我的关注（公开）', 'api/picsive/get/idfollowing/', {'restrict': 'public', 'totalPage': '1', 'groupIndex': '0'}),
                ),
                _buildListTileCard(
                  icon: Icons.people_alt_outlined,
                  title: '隐藏关注',
                  subtitle: '查看画师列表',
                  onTap: _loading ? null : () => _openGallery('我的关注（隐藏）', 'api/picsive/get/idfollowing/', {'restrict': 'private', 'totalPage': '1', 'groupIndex': '0'}),
                ),

                _buildSectionHeader('发现', Icons.explore_outlined),
                _buildListTileCard(
                  icon: Icons.new_releases_outlined,
                  title: '关注者新作',
                  subtitle: '公开',
                  onTap: _loading ? null : () => _openGallery('关注的新作（公开）', 'api/picsive/get/newtome/', {'restrict': 'public', 'totalPage': '1', 'groupIndex': '0'}),
                ),
                _buildListTileCard(
                  icon: Icons.recommend_outlined,
                  title: '推荐作品',
                  subtitle: '插画',
                  onTap: _loading ? null : () => _openGallery('推荐（插画）', 'api/picsive/get/recommend/', {'type': 'illust', 'totalPage': '1', 'groupIndex': '0'}),
                ),
                _buildListTileCard(
                  icon: Icons.book_outlined,
                  title: '推荐作品',
                  subtitle: '漫画',
                  onTap: _loading ? null : () => _openGallery('推荐（漫画）', 'api/picsive/get/recommend/', {'type': 'manga', 'totalPage': '1', 'groupIndex': '0'}),
                ),
              ],
              
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ],
    );
  }
}
