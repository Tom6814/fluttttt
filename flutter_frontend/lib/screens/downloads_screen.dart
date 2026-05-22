import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../main.dart';
import '../widgets/status_banner.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  Timer? _timer;
  bool _loading = false;
  String? _error;
  Map<String, dynamic> _info = const {};
  Map<String, dynamic> _status = const {};
  DateTime? _lastUpdatedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_loading) return;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      _loading = true;
    }
    try {
      final rep = await context.biuApi.getJson(
        'api/picsive/get/dl_info/',
        query: {'key': '__all__'},
      );
      final msg = (rep['msg'] as Map?)?.cast<String, dynamic>() ?? const {};
      final rst = (msg['rst'] as Map?)?.cast<String, dynamic>() ?? const {};
      final info = (rst['info'] as Map?)?.cast<String, dynamic>() ?? const {};
      final status = (rst['status'] as Map?)?.cast<String, dynamic>() ?? const {};
      if (!mounted) return;
      setState(() {
        _info = info;
        _status = status;
        _lastUpdatedAt = DateTime.now();
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _stopGroup(String key) async {
    try {
      await context.biuApi.getJson('api/picsive/do/dl_stop/', query: {'key': key});
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已发送停止请求')));
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  String _fmtBytes(num v) {
    if (v.isNaN) return '0 B';
    final n = max(0, v.toDouble());
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var idx = 0;
    var x = n;
    while (x >= 1024 && idx < units.length - 1) {
      x /= 1024;
      idx += 1;
    }
    final fixed = x >= 100 ? x.toStringAsFixed(0) : (x >= 10 ? x.toStringAsFixed(1) : x.toStringAsFixed(2));
    return '$fixed ${units[idx]}';
  }

  String _fmtSpeed(num v) => '${_fmtBytes(v)}/s';

  String _fmtEta(num remainBytes, num speed) {
    if (speed <= 0 || remainBytes <= 0) return '--';
    final sec = (remainBytes / speed).round();
    if (sec < 60) return '${sec}s';
    final min = sec ~/ 60;
    final s = sec % 60;
    if (min < 60) return '${min}m ${s}s';
    final h = min ~/ 60;
    final m = min % 60;
    return '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final keys = _info.keys.toList()..sort();
    return CustomScrollView(
      slivers: [
        SliverAppBar.large(
          title: const Text('下载进度'),
          actions: [
            IconButton(
              onPressed: _loading ? null : () => _refresh(),
              icon: const Icon(Icons.refresh),
              tooltip: '刷新',
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (_lastUpdatedAt != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '更新：${_lastUpdatedAt!.toIso8601String().replaceFirst("T", " ").split(".").first}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                StatusBanner(
                  icon: Icons.error_outline,
                  title: '刷新失败',
                  subtitle: _error!,
                  color: Theme.of(context).colorScheme.errorContainer,
                ),
              ],
              const SizedBox(height: 12),
              if (keys.isEmpty)
                const Center(child: Padding(padding: EdgeInsets.only(top: 80), child: Text('暂无下载任务'))),
              for (final key in keys) ...[
                _GroupCard(
                  groupKey: key,
                  info: (_info[key] as Map?)?.cast<String, dynamic>() ?? const {},
                  status: (_status[key] as List?)?.map((e) => e.toString()).toList() ?? const [],
                  fmtBytes: _fmtBytes,
                  fmtSpeed: _fmtSpeed,
                  fmtEta: _fmtEta,
                  onStop: () => _stopGroup(key),
                ),
                const SizedBox(height: 12),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.groupKey,
    required this.info,
    required this.status,
    required this.fmtBytes,
    required this.fmtSpeed,
    required this.fmtEta,
    required this.onStop,
  });

  final String groupKey;
  final Map<String, dynamic> info;
  final List<String> status;
  final String Function(num) fmtBytes;
  final String Function(num) fmtSpeed;
  final String Function(num, num) fmtEta;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final totalSize = (info['totalSize'] as num?) ?? 0;
    final ingSize = (info['totalIngSize'] as num?) ?? 0;
    final speed = (info['totalIngSpeed'] as num?) ?? 0;
    final tasks = (info['tasks'] as List?) ?? const [];
    final p = (totalSize > 0) ? (ingSize / totalSize).clamp(0, 1).toDouble() : null;
    final remain = max(0, totalSize - ingSize);
    final allDone = status.isNotEmpty && status.every((s) => s == 'done');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    groupKey,
                    style: Theme.of(context).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!allDone) TextButton(onPressed: onStop, child: const Text('停止')),
              ],
            ),
            const SizedBox(height: 6),
            if (!allDone) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${fmtBytes(ingSize)} / ${fmtBytes(totalSize)} · ${fmtSpeed(speed)} · ETA ${fmtEta(remain, speed)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (p != null) LinearProgressIndicator(value: p) else const LinearProgressIndicator(),
              const SizedBox(height: 10),
              for (var i = 0; i < tasks.length; i++)
                _TaskRow(
                  idx: i,
                  task: (tasks[i] as Map?)?.cast<String, dynamic>() ?? const {},
                  status: i < status.length ? status[i] : 'unknown',
                  fmtBytes: fmtBytes,
                  fmtSpeed: fmtSpeed,
                ),
            ] else
              Text('已完成', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.idx,
    required this.task,
    required this.status,
    required this.fmtBytes,
    required this.fmtSpeed,
  });

  final int idx;
  final Map<String, dynamic> task;
  final String status;
  final String Function(num) fmtBytes;
  final String Function(num) fmtSpeed;

  Color? _statusColor(ColorScheme scheme) {
    if (status == 'done') return Colors.green;
    if (status == 'failed') return scheme.error;
    if (status == 'waiting') return Colors.orange;
    if (status == 'running') return Colors.blue;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final saveName = (task['saveName'] ?? '').toString();
    final url = (task['url'] ?? '').toString();
    final size = (task['size'] as num?) ?? -1;
    final ingSize = (task['ingSize'] as num?) ?? 0;
    final speed = (task['ingSpeed'] as num?) ?? 0;
    final retry = (task['retryNum'] ?? 0).toString();
    final err = task['errMsg'];
    String? errText;
    if (err is List && err.length >= 2) {
      final t = (err[1] ?? '').toString();
      if (t.isNotEmpty && t != 'None') errText = t;
    }
    final p = (size > 0) ? (ingSize / size).clamp(0, 1).toDouble() : null;
    final title = saveName.isNotEmpty ? saveName : (url.isNotEmpty ? url : 'task#$idx');
    final scheme = Theme.of(context).colorScheme;
    final hideProgress = status == 'done';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _statusColor(scheme) ?? scheme.outlineVariant,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                status,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (!hideProgress) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${fmtBytes(ingSize)} / ${size > 0 ? fmtBytes(size) : "--"} · ${fmtSpeed(speed)} · retry $retry',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (p != null) LinearProgressIndicator(value: p) else const SizedBox.shrink(),
          ],
          if (status == 'failed' && errText != null) ...[
            const SizedBox(height: 6),
            Text(
              errText,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
        ],
      ),
    );
  }
}
