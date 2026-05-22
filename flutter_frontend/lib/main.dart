import 'package:flutter/material.dart';

import 'api/biu_api.dart';
import 'screens/gallery_screen.dart';
import 'screens/main_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/work_detail_screen.dart';
import 'state/app_settings.dart';

void main() {
  final settings = AppSettings();
  runApp(PicsiveApp(settings: settings));
}

class PicsiveApp extends StatelessWidget {
  final AppSettings settings;

  const PicsiveApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return _App(settings: settings);
  }
}

class _App extends StatefulWidget {
  final AppSettings settings;

  const _App({required this.settings});

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  @override
  void initState() {
    super.initState();
    widget.settings.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.settings,
      builder: (context, _) {
        final seed = widget.settings.seedColor;
        ThemeData buildTheme(Brightness brightness) {
          final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
          final base = ThemeData(colorScheme: scheme, useMaterial3: true);
          return base.copyWith(
            appBarTheme: AppBarTheme(
              centerTitle: false,
              backgroundColor: scheme.surface,
              surfaceTintColor: scheme.surfaceTint,
            ),
            cardTheme: const CardThemeData().copyWith(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              clipBehavior: Clip.antiAlias,
            ),
            dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.7)),
            snackBarTheme: SnackBarThemeData(
              behavior: SnackBarBehavior.floating,
              backgroundColor: scheme.inverseSurface,
              contentTextStyle: TextStyle(color: scheme.onInverseSurface),
            ),
            inputDecorationTheme: InputDecorationTheme(
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: scheme.primary, width: 1.6),
              ),
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            chipTheme: base.chipTheme.copyWith(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            listTileTheme: const ListTileThemeData(
              contentPadding: EdgeInsets.symmetric(horizontal: 16),
            ),
          );
        }
        return MaterialApp(
          title: 'Picsive',
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: widget.settings.themeMode,
          onGenerateRoute: (settings) {
            if (settings.name == '/gallery') {
              final args = settings.arguments as Map<String, dynamic>;
              return MaterialPageRoute(
                builder: (_) => GalleryScreen(
                  title: args['title'],
                  apiPath: args['apiPath'],
                  apiQuery: Map<String, String>.from(args['apiQuery']),
                ),
              );
            }
            if (settings.name == '/work') {
              final args = settings.arguments as Map<String, dynamic>;
              return MaterialPageRoute(
                builder: (_) => WorkDetailScreen(
                  workId: args['workId'].toString(),
                  initialTitle: args['title']?.toString(),
                  initialItem: (args['item'] as Map?)?.cast<String, dynamic>(),
                ),
              );
            }
            return null;
          },
          routes: {
            '/': (_) => const MainScreen(),
            '/setup': (_) => const SetupScreen(),
          },
          builder: (context, child) {
            return _SettingsScope(
              settings: widget.settings,
              child: _BiuScope(
                api: BiuApi(origin: const bool.fromEnvironment('dart.vm.product') ? null : 'http://127.0.0.1:4002'),
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
        );
      },
    );
  }
}

class _BiuScope extends InheritedWidget {
  const _BiuScope({required this.api, required super.child});

  final BiuApi api;

  static BiuApi apiOf(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<_BiuScope>();
    return (element!.widget as _BiuScope).api;
  }

  @override
  bool updateShouldNotify(_BiuScope oldWidget) => false;
}

extension BiuApiX on BuildContext {
  BiuApi get biuApi => _BiuScope.apiOf(this);
}

class _SettingsScope extends InheritedNotifier<AppSettings> {
  const _SettingsScope({required AppSettings settings, required super.child})
      : super(notifier: settings);

  static AppSettings of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SettingsScope>();
    return scope!.notifier!;
  }
}

extension AppSettingsX on BuildContext {
  AppSettings get appSettings => _SettingsScope.of(this);
}
