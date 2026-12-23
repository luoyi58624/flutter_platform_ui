import 'package:base_ui/base_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'src/pages/home.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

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
        ],
      ),
      child: ElComponentProvider(
        components: const MyComponents(),
        child: WidgetsApp(
          color: const Color(0xffffffff),
          showPerformanceOverlay: true,
          supportedLocales: const [Locale('en'), Locale('zh'), Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')],
          localizationsDelegates: const [GlobalWidgetsLocalizations.delegate],
          builder: (context, _) => Overlay.wrap(child: const HomePage()),
        ),
      ),
    );
  }
}

/// 示例直接复用基础菜单展示右键命令和选区操作。
class MyComponents extends ElComponents {
  const MyComponents();

  static const _menu = ElMenuStyle(
    style: ElStyle(bgColor: Color(0xffeeeeee), color: Color(0xff242424)),
    itemStyle: ElStyle(
      minHeight: 28,
      padding: EdgeInsets.symmetric(horizontal: 8),
      onFocus: ElStyle(bgColor: Color(0xffffffff)),
      onSelected: ElStyle(bgColor: Color(0xffffffff)),
      onDisabled: ElStyle(color: Color(0xff888888)),
    ),
    dividerStyle: ElStyle(height: 1, bgColor: Color(0xffcccccc)),
    leadingGap: 8,
    shortcutGap: 24,
    submenuIcon: '›',
  );

  @override
  ElMenuStyleBuilder get menuStyleBuilder => (_) => _menu;

  @override
  ElSelectionStyleBuilder get selectionStyleBuilder =>
      (_) => const ElStyle(bgColor: Color(0xff3367d1), color: Color(0xffffffff));

  @override
  ElFloatingToolbarBuilder get floatingToolbarBuilder =>
      (_, items, {required isAbove}) => ElMenu(items: items, style: _menu, autofocus: false);

  @override
  ElContextMenuContentBuilder get contextMenuContentBuilder => floatingToolbarBuilder;
}
