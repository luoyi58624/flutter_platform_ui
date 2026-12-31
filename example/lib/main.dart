import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'main_event.dart' show RenderBoxEventDemo;
import 'src/commons/shortcuts/index.dart';
import 'src/examples/ide/index.dart';
import 'src/pages/button.dart';
import 'src/pages/checkbox.dart';
import 'src/pages/context_menu.dart';
import 'src/pages/dafeiyu_ui.dart';
import 'src/pages/div_particles.dart';
import 'src/pages/drawer.dart';
import 'src/pages/editor.dart';
import 'src/pages/example_page.dart';
import 'src/pages/home.dart';
import 'src/pages/input.dart';
import 'src/pages/large_editor.dart';
import 'src/pages/pelican_bike/index.dart';
import 'src/pages/platform_button/index.dart' show DesktopComponents, PlatformComponents, PlatfromCompoentExample;
import 'src/pages/radio.dart';
import 'src/pages/refresh.dart';
import 'src/pages/rich_text.dart';
import 'src/pages/scroll_performance.dart';
import 'src/pages/selection.dart';
import 'src/pages/shortcut_test.dart';
import 'src/pages/slider.dart';
import 'src/pages/style_transition/index.dart';
import 'src/pages/switch.dart';
import 'src/pages/tag.dart';

void main() {
  Components.instance = const .new();
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  @override
  void initState() {
    super.initState();
    // 仅在尚未选择平台时安装默认实现，重挂应用时保留新选择。
    if (PlatformComponents.instance.runtimeType == PlatformComponents) {
      PlatformComponents.instance = const DesktopComponents();
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: PlatformComponents.changes,
    builder: (_, platform, _) => _AppSession(key: ObjectKey(platform)),
  );
}

/// 平台切换时整棵应用树重新挂载，导航栈和快捷键历史一并重置。
class _AppSession extends StatefulWidget {
  const _AppSession({super.key});

  @override
  State<_AppSession> createState() => _AppSessionState();
}

class _AppSessionState extends State<_AppSession> {
  final _shortcuts = AppShortcuts();

  @override
  void dispose() {
    _shortcuts.history.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return App(
      style: const .new(
        onSelection: .new(bgColor: .new(0xff3367d1), color: .new(0xffffffff)),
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
          '/button-spi': (_) => const PlatfromCompoentExample(),
          '/checkbox': (_) => const CheckboxPage(),
          '/context-menu': (_) => ContextMenuPage(shortcuts: _shortcuts),
          '/dafeiyu-ui': (_) => const DafeiyuUiPage(),
          '/div-particles': (_) => const DivParticlesPage(),
          '/drawer': (_) => const DrawerPage(),
          '/editor': (_) => const EditorPage(),
          '/event': (_) => ExamplePage(
            title: 'RenderBox 事件',
            // 目录保留 Flutter 默认派发，由 Scroll 提交这条命中路径，不接管整个 view。
            child: Center(child: Scroll(children: [RenderBoxEventDemo()])),
          ),
          '/ide': (_) => const IdePanelPage(),
          '/input': (_) => const InputPage(),
          '/large-editor': (_) => const LargeEditorPage(),
          '/pelican-bike': (_) => const PelicanBikePage(),
          '/radio': (_) => const RadioPage(),
          '/refresh': (_) => const RefreshPage(),
          '/rich-text': (_) => const RichTextPage(),
          '/scroll-performance': (_) => const ScrollPerformancePage(),
          '/selection': (_) => const SelectionPage(),
          '/slider': (_) => const SliderPage(),
          '/starting': (_) => const StyleTransitionPage(),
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
