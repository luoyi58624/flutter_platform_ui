import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';
import '../../../testing.dart' show RenderDivBinding, TextEngine;

class const _Desktop() extends Components {
  @override
  FloatingToolbarState createFloatingToolbarState() => _AnchoredToolbar();
}

class _AnchoredToolbar extends FloatingToolbarState {
  @override
  bool get touchSelection => false;

  @override
  (Style, Style?, MenuStyle) buildDefaultStyle() {
    final (panel, action, _) = super.buildDefaultStyle();
    final mobile = PlatformMenuStyle.mobile;
    return (panel, action, mobile.copyWith(style: mobile.style!.merge(action)));
  }
}

void main() {
  final more = find.byKey(ValueKey('floating-toolbar-more'));
  final bar = find.byType(FloatingToolbar);
  final panel = find.byKey(ValueKey('floating-toolbar-overflow'));
  Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);

  Widget scene({required VoidCallback outside, required ValueChanged<int> run, FocusNode? focus}) {
    final original = Components.instance;
    addTearDown(() => Components.instance = original);
    Components.instance = const _Desktop();
    return ElTestApp(
      home: Focus(
        focusNode: focus,
        autofocus: true,
        child: Stack(
          fit: .expand,
          children: [
            Div(event: Event(onTap: (_) => outside())),
            Center(
              child: Div(
                style: Style(maxWidth: 190),
                child: FloatingToolbar(
                  style: Style(bgColor: Color(0xff123456)),
                  actionStyle: Style(fontSize: 18, fontWeight: .w600),
                  items: [
                    MenuItem(title: 'Copy', onPressed: () => run(-1)),
                    for (var i = 0; i < 2; i++) MenuItem(title: 'Long operation $i', onPressed: () => run(i)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  testWidgets('系统字距变化时按整项收纳，主栏不截断文字', (tester) async {
    const labels = ['Cut', 'Copy', 'Share', 'Paste'];
    final calls = <String>[];
    // 复用同一个工具条实例，验证仅系统排版设置变化也能触发重新收纳。
    final content = Center(
      child: Div(
        style: Style(maxWidth: 350),
        child: FloatingToolbar(
          items: [for (final name in labels) MenuItem(title: name, onPressed: () => calls.add(name))],
        ),
      ),
    );
    Widget toolbar(double spacing) => ElTestApp(
      home: MediaQuery(
        data: MediaQueryData(letterSpacingOverride: spacing),
        child: content,
      ),
    );

    await tester.pumpWidget(toolbar(0));
    expect(more, findsNothing);
    await tester.pumpWidget(toolbar(4));
    for (final name in labels.take(3)) {
      final renderDiv = tester.renderObject<RenderDiv>(label(name));
      expect((renderDiv.content as TextEngine).textOverflows, isFalse, reason: name);
    }
    expect(label('Paste'), findsNothing);
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.tap(label('Paste'));
    await tester.pumpAndSettle();
    expect(calls, ['Paste']);
    await tester.pumpWidget(toolbar(0));
    expect(more, findsNothing);
    expect(label('Paste'), findsOneWidget);
  });

  testWidgets('标题和短后缀各取自然宽度，计入自定义内边距', (tester) async {
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: FloatingToolbar(
            actionStyle: Style(padding: .symmetric(horizontal: 20)),
            items: [MenuItem(title: 'Select all', trailing: 'A', onPressed: () {})],
          ),
        ),
      ),
    );
    final title = tester.renderObject<RenderDiv>(label('Select all'));
    expect((title.content as TextEngine).textOverflows, isFalse);
    expect(tester.getSize(bar).width, 40 + title.size.width + 8 + tester.getSize(label('A')).width);
  });

  testWidgets('面板自身的宽度限制和内边距也参与收纳，自定义图标只挂载一次', (tester) async {
    final icon = GlobalKey();
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: FloatingToolbar(
            style: Style(maxWidth: 210, padding: .symmetric(horizontal: 12)),
            items: [
              MenuItem(
                leading: SizedBox(key: icon),
                title: 'Copy',
                onPressed: () {},
              ),
              MenuItem(title: 'Paste', onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(icon, skipOffstage: false), findsOneWidget);
    expect(label('Copy'), findsOneWidget);
    expect(label('Paste'), findsNothing);
    expect(more, findsOneWidget);
    expect(tester.getSize(bar).width, lessThanOrEqualTo(210));
  });

  testWidgets('没有 Overlay 时允许横向滚动，不压缩命令宽度', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(
          child: SizedBox(
            width: 120,
            child: FloatingToolbar(
              items: [
                MenuItem(title: 'Select all', onPressed: () {}),
                MenuItem(title: 'Copy', onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    expect(more, findsNothing);
    expect(tester.getSize(label('Select all')).width, greaterThan(120));
    final scroll = tester.state<ScrollState>(find.byType(Scroll));
    await scroll.scrollToEnd();
    await tester.pumpAndSettle();
    expect(label('Copy').hitTestable(), findsOneWidget);
  });

  testWidgets('自定义字号同时参与主栏宽度测量与绘制，锚点模式主栏不缩放且外部点击穿透', (tester) async {
    var outside = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(scene(outside: () => outside++, run: (_) {}, focus: focus));
    await tester.pumpAndSettle();
    expect(tester.getSize(bar).width, 140);
    final rect = tester.getRect(bar);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(tester.getRect(bar), rect);
    expect(focus.hasPrimaryFocus, isTrue);
    final menu = tester.widget<Menu>(find.descendant(of: panel, matching: find.byType(Menu)));
    expect(menu.touchSelection, isFalse);
    expect(menu.style.style!.fontWeight, FontWeight.w600);
    await tester.tapAt(Offset(5, 5));
    await tester.pump();
    expect(outside, 1);
    await tester.pump(Duration(milliseconds: 114));
    expect(panel, findsOneWidget);
    await tester.pump(Duration(milliseconds: 2));
    await tester.pump();
    expect(panel, findsNothing);
  });

  testWidgets('普通锚点面板拖到另一行不会滑选，单击仍执行一次且关闭', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(scene(outside: () {}, run: calls.add));
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(label('Long operation 0')));
    await drag.moveTo(tester.getCenter(label('Long operation 1')));
    await drag.up();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(panel, findsOneWidget);
    await tester.tap(label('Long operation 1'));
    await tester.pumpAndSettle();
    expect(calls, [1]);
    expect(panel, findsNothing);
  });
}
