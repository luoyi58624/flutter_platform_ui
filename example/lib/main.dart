import 'package:base_ui/base_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'src/commons/shortcuts/index.dart';
import 'src/pages/button.dart';
import 'src/pages/checkbox.dart';
import 'src/pages/context_menu.dart';
import 'src/pages/drawer.dart';
import 'src/pages/editor.dart';
import 'src/pages/home.dart';
import 'src/pages/input.dart';
import 'src/pages/large_editor.dart';
import 'src/pages/radio.dart';
import 'src/pages/rich_text.dart';
import 'src/pages/selection.dart';
import 'src/pages/shortcut_test.dart';
import 'src/pages/slider.dart';
import 'src/pages/switch.dart';
import 'src/pages/tag.dart';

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
    return ComponentProvider(
      components: const MyComponents(),
      style: const Style(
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
          '/checkbox': (_) => const CheckboxPage(),
          '/context-menu': (_) => ContextMenuPage(shortcuts: _shortcuts),
          '/drawer': (_) => const DrawerPage(),
          '/editor': (_) => const EditorPage(),
          '/input': (_) => const InputPage(),
          '/large-editor': (_) => const LargeEditorPage(),
          '/radio': (_) => const RadioPage(),
          '/rich-text': (_) => const RichTextPage(),
          '/selection': (_) => const SelectionPage(),
          '/slider': (_) => const SliderPage(),
          '/switch': (_) => const SwitchPage(),
          '/tag': (_) => const TagPage(),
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
    );
  }
}

/// 保留中性主题变量，只覆盖文档和编辑器的选区配色。
class MyComponents extends Components {
  const MyComponents();

  // @override
  // bool get isDesktop => false;

  @override
  Style get style => super.style.merge(
    const Style(
      onSelection: Style(bgColor: Color(0xff3367d1), color: Color(0xffffffff)),
    ),
  );
}
