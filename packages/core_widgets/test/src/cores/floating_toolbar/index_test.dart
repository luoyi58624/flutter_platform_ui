import 'package:core_widgets/base_widgets.dart' show Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_finders.dart' show ElTextFinders;

void main() {
  final panel = find.byKey(const ValueKey('floating-toolbar-overflow'));

  testWidgets('工具条按 500 字重排版，分割线跟随亮暗主题变量', (tester) async {
    const light = Color(0xff123456);
    const dark = Color(0xffabcdef);
    final brightness = ValueNotifier(Brightness.light);
    addTearDown(brightness.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: Color(0xffffffff),
        builder: (_, _) => ValueListenableBuilder(
          valueListenable: brightness,
          builder: (_, value, child) => ThemeModeProvider(
            data: ThemeModeData(brightness: value),
            child: child!,
          ),
          child: Div(
            style: const Style(
              vars: {Tokens.dividerColor: light},
              onDark: Style(vars: {Tokens.dividerColor: dark}),
            ),
            child: Center(
              child: FloatingToolbar(
                items: [
                  MenuItem(title: '复制'),
                  MenuItem.divider(),
                  MenuItem(title: '全选'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final line = find.byWidgetPredicate((w) => w is Div && w.style?.width == 1 && w.style?.height == 20);
    expect(tester.getSize(line), Size(1, 20));
    ResolvedStyle resolved() => tester.renderObject<RenderDiv>(line).committedResolvedStyle;
    expect(resolved().textStyle.fontWeight, FontWeight.w500);
    expect(resolved().box.bgColor, light);
    brightness.value = .dark;
    await tester.pumpAndSettle();
    expect(resolved().box.bgColor, dark);
  });

  for (final rtl in [true, false]) {
    testWidgets('工具条按可用宽度收纳操作，保留禁用状态和方向：rtl=$rtl', (tester) async {
      int? selected;
      Widget toolbar(double width) => WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: Directionality(
            textDirection: rtl ? .rtl : .ltr,
            child: Center(
              child: SizedBox(
                width: width,
                child: FloatingToolbar(
                  items: List.generate(
                    5,
                    (i) => MenuItem(title: '$i', disabled: i == 0, onPressed: () => selected = i),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final more = find.byKey(const ValueKey('floating-toolbar-more'));
      await tester.pumpWidget(toolbar(132));
      expect(find.elText('4'), findsNothing);
      expect(tester.getCenter(more).dx < tester.getCenter(find.elText('0')).dx, rtl);
      await tester.tapAt(tester.getCenter(find.elText('0')));
      expect(selected, isNull);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      await tester.pumpWidget(toolbar(500));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(more, findsNothing);
      await tester.tap(find.elText('4'));
      expect(selected, 4);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('工具栏采用浅色圆角和三点，溢出动作在独立菜单内可用', (tester) async {
    int? selected;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (context, _) => Overlay.wrap(
          child: Div(
            style: const Style(alignment: .center),
            child: Div(
              style: const Style(width: 186),
              child: FloatingToolbar(
                items: List.generate(6, (i) => MenuItem(title: '按钮$i', onPressed: () => selected = i)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bar = find.byType(FloatingToolbar);
    expect(tester.getSize(bar).height, 42);
    final surface = tester
        .widgetList<Div>(find.descendant(of: bar, matching: find.byType(Div)))
        .singleWhere((view) => view.style?.backdropFilter != null);
    expect(surface.style?.bgColor, const Color(0xeafdfdfd));
    expect(surface.style?.borderRadius, BorderRadius.circular(10));
    expect(find.elText('按钮5'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('floating-toolbar-more')));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    final menu = tester.widget<Menu>(find.descendant(of: panel, matching: find.byType(Menu)));
    expect(menu.style, PlatformMenuStyle.mobile);
    expect(menu.autofocus, isFalse);
    await tester.tap(find.elText('按钮5'));
    await tester.pumpAndSettle();
    expect(selected, 5);
    expect(panel, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
