import 'package:base_ui/base_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'src/commons/shortcuts/index.dart';
import 'src/pages/button.dart';
import 'src/pages/context_menu.dart';
import 'src/pages/editor.dart';
import 'src/pages/home.dart';
import 'src/pages/selection.dart';
import 'src/pages/shortcut_test.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  final _shortcuts = AppShortcuts();

  @override
  void dispose() {
    _shortcuts.history.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ElView(
      style: ElStyle(
        fontFamilyFallback: [
          // '.AppleSystemUIFont',
          // 'PingFang SC',
          // 'Segoe UI',
          // 'Noto Sans SC',
          '微软雅黑',
          'Microsoft YaHei',
          'Segoe UI Symbol',
        ],
      ),
      child: ElComponentProvider(
        components: const MyComponents(),
        child: WidgetsApp(
          color: const Color(0xffffffff),
          debugShowCheckedModeBanner: false,
          supportedLocales: const [
            Locale('en'),
            Locale('zh'),
            Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
          ],
          localizationsDelegates: const [GlobalWidgetsLocalizations.delegate],
          navigatorObservers: [_shortcuts.history],
          builder: _shortcuts.wrap,
          home: HomePage(onOpenTestPage: _shortcuts.openTestPage),
          routes: {
            AppShortcuts.testRoute: (_) => const ShortcutTestPage(),
            '/button': (_) => const ButtonPage(),
            '/context-menu': (_) => ContextMenuPage(shortcuts: _shortcuts),
            '/editor': (_) => const EditorPage(),
            '/selection': (_) => const SelectionPage(),
            '/virtual-selection': (_) => const SelectionPage(virtual: true),
          },
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
            transitionDuration: const Duration(milliseconds: 160),
            reverseTransitionDuration: const Duration(milliseconds: 120),
            transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
          ),
        ),
      ),
    );
  }
}

/// 示例只覆盖选区配色，菜单和移动端工具条沿用组件库默认样式。
class MyComponents extends ElComponents {
  const MyComponents();

  @override
  ElSelectionStyleBuilder get selectionStyleBuilder =>
      (_) => const ElStyle(bgColor: Color(0xff3367d1), color: Color(0xffffffff));
}
