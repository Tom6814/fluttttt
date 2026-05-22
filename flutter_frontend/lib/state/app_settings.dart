import 'dart:convert';

import 'package:flutter/material.dart';

import '../utils/kv_store.dart';

enum ThemeModeSetting { system, light, dark }

enum GalleryDisplayMode { grid, list, large }

enum ImageQuality { small, medium, large }

enum DetailImagePolicy { previewThenTapOriginal, originalDirect }

class AppSettings extends ChangeNotifier {
  static const String storageKey = 'picsive_app_settings';

  ThemeModeSetting themeModeSetting = ThemeModeSetting.system;
  String themeSeed = 'blue';
  GalleryDisplayMode galleryDisplayMode = GalleryDisplayMode.grid;
  String imageQualityOrder = 'medium,large,small';
  ImageQuality detailDefaultQuality = ImageQuality.medium;
  DetailImagePolicy detailImagePolicy = DetailImagePolicy.previewThenTapOriginal;
  int detailPrefetchCount = 2;
  bool galleryAutoLoadMore = true;

  final KvStore _store = KvStore();

  ThemeMode get themeMode {
    switch (themeModeSetting) {
      case ThemeModeSetting.system:
        return ThemeMode.system;
      case ThemeModeSetting.light:
        return ThemeMode.light;
      case ThemeModeSetting.dark:
        return ThemeMode.dark;
    }
  }

  Color get seedColor => seedPresets[themeSeed] ?? const Color(0xFF3B82F6);

  static const Map<String, Color> seedPresets = {
    'blue': Color(0xFF3B82F6),
    'purple': Color(0xFF8B5CF6),
    'teal': Color(0xFF14B8A6),
    'green': Color(0xFF22C55E),
    'orange': Color(0xFFF97316),
    'pink': Color(0xFFEC4899),
  };

  static const Map<String, String> seedPresetNames = {
    'blue': '蓝色',
    'purple': '紫色',
    'teal': '青色',
    'green': '绿色',
    'orange': '橙色',
    'pink': '粉色',
  };

  static const Map<ThemeModeSetting, String> themeModeNames = {
    ThemeModeSetting.system: '跟随系统',
    ThemeModeSetting.light: '浅色',
    ThemeModeSetting.dark: '暗色',
  };

  static const Map<GalleryDisplayMode, String> galleryDisplayModeNames = {
    GalleryDisplayMode.grid: '网格',
    GalleryDisplayMode.list: '列表',
    GalleryDisplayMode.large: '大图',
  };

  static const Map<ImageQuality, String> imageQualityNames = {
    ImageQuality.small: 'small',
    ImageQuality.medium: 'medium',
    ImageQuality.large: 'large',
  };

  static const Map<DetailImagePolicy, String> detailImagePolicyNames = {
    DetailImagePolicy.previewThenTapOriginal: '点图看原图',
    DetailImagePolicy.originalDirect: '直接显示原图',
  };

  static const Map<String, String> imageQualityOrderNames = {
    'small,medium,large': 'small → medium → large',
    'small,large,medium': 'small → large → medium',
    'medium,small,large': 'medium → small → large',
    'medium,large,small': 'medium → large → small',
    'large,small,medium': 'large → small → medium',
    'large,medium,small': 'large → medium → small',
  };

  List<ImageQuality> get imageQualityPriority {
    final parts = imageQualityOrder.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final out = <ImageQuality>[];
    for (final p in parts) {
      final q = ImageQuality.values.firstWhere(
        (e) => e.name == p,
        orElse: () => ImageQuality.medium,
      );
      if (!out.contains(q)) out.add(q);
    }
    for (final q in ImageQuality.values) {
      if (!out.contains(q)) out.add(q);
    }
    return out;
  }

  Future<void> load() async {
    final raw = _store.get(storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final obj = jsonDecode(raw);
      if (obj is! Map) return;
      final t = obj['themeMode']?.toString();
      final s = obj['themeSeed']?.toString();
      final g = obj['galleryDisplayMode']?.toString();
      final qo = obj['imageQualityOrder']?.toString();
      final dq = obj['detailDefaultQuality']?.toString();
      final dp = obj['detailImagePolicy']?.toString();
      final pc = obj['detailPrefetchCount'];
      final am = obj['galleryAutoLoadMore'];
      if (t != null) {
        themeModeSetting = ThemeModeSetting.values.firstWhere(
          (e) => e.name == t,
          orElse: () => ThemeModeSetting.system,
        );
      }
      if (s != null && seedPresets.containsKey(s)) themeSeed = s;
      if (g != null) {
        galleryDisplayMode = GalleryDisplayMode.values.firstWhere(
          (e) => e.name == g,
          orElse: () => GalleryDisplayMode.grid,
        );
      }
      if (qo != null && imageQualityOrderNames.containsKey(qo)) imageQualityOrder = qo;
      if (dq != null) {
        detailDefaultQuality = ImageQuality.values.firstWhere(
          (e) => e.name == dq,
          orElse: () => ImageQuality.medium,
        );
      }
      if (dp != null) {
        detailImagePolicy = DetailImagePolicy.values.firstWhere(
          (e) => e.name == dp,
          orElse: () => DetailImagePolicy.previewThenTapOriginal,
        );
      }
      if (pc is num) {
        final v = pc.toInt();
        if (v >= 0 && v <= 20) detailPrefetchCount = v;
      }
      if (am is bool) galleryAutoLoadMore = am;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    final obj = {
      'themeMode': themeModeSetting.name,
      'themeSeed': themeSeed,
      'galleryDisplayMode': galleryDisplayMode.name,
      'imageQualityOrder': imageQualityOrder,
      'detailDefaultQuality': detailDefaultQuality.name,
      'detailImagePolicy': detailImagePolicy.name,
      'detailPrefetchCount': detailPrefetchCount,
      'galleryAutoLoadMore': galleryAutoLoadMore,
    };
    await _store.set(storageKey, jsonEncode(obj));
  }

  Future<void> setThemeMode(ThemeModeSetting v) async {
    if (themeModeSetting == v) return;
    themeModeSetting = v;
    await _save();
    notifyListeners();
  }

  Future<void> setThemeSeed(String v) async {
    if (themeSeed == v) return;
    if (!seedPresets.containsKey(v)) return;
    themeSeed = v;
    await _save();
    notifyListeners();
  }

  Future<void> setGalleryDisplayMode(GalleryDisplayMode v) async {
    if (galleryDisplayMode == v) return;
    galleryDisplayMode = v;
    await _save();
    notifyListeners();
  }

  Future<void> setImageQualityOrder(String v) async {
    if (imageQualityOrder == v) return;
    if (!imageQualityOrderNames.containsKey(v)) return;
    imageQualityOrder = v;
    await _save();
    notifyListeners();
  }

  Future<void> setDetailDefaultQuality(ImageQuality v) async {
    if (detailDefaultQuality == v) return;
    detailDefaultQuality = v;
    await _save();
    notifyListeners();
  }

  Future<void> setDetailImagePolicy(DetailImagePolicy v) async {
    if (detailImagePolicy == v) return;
    detailImagePolicy = v;
    await _save();
    notifyListeners();
  }

  Future<void> setDetailPrefetchCount(int v) async {
    final nv = v.clamp(0, 20);
    if (detailPrefetchCount == nv) return;
    detailPrefetchCount = nv;
    await _save();
    notifyListeners();
  }

  Future<void> setGalleryAutoLoadMore(bool v) async {
    if (galleryAutoLoadMore == v) return;
    galleryAutoLoadMore = v;
    await _save();
    notifyListeners();
  }
}
