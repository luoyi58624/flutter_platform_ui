import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  Widget host(Widget child) => App(
    child: ElTestApp(
      home: Center(child: SizedBox(width: 240, child: child)),
    ),
  );

  testWidgets('外层封装可订阅分组默认值，消费后子控件不重复继承', (tester) async {
    final reads = <double?>[];
    final tile = Builder(
      builder: (context) {
        reads.add(ListGroup.maybeOf(context)?.spacing);
        return ListTile(
          title: Builder(
            builder: (context) {
              expect(ListGroup.maybeOf(context), isNull);
              return const SizedBox.square(dimension: 12);
            },
          ),
        );
      },
    );
    for (final spacing in [4.0, 8.0]) {
      await tester.pumpWidget(host(ListGroup(spacing: spacing, children: [tile])));
      expect(reads.last, spacing);
    }
    await tester.pumpWidget(host(tile));
    expect(reads.last, isNull);
  });

  testWidgets('默认行有留白和选中反馈，只有可点击行带悬停效果', (tester) async {
    const title = SizedBox(height: 16);
    await tester.pumpWidget(
      host(
        ListGroup(
          children: [
            const ListTile(title: title),
            ListTile(title: title, selected: true, onTap: (_) {}),
          ],
        ),
      ),
    );
    final rows = find.descendant(of: find.byType(ListGroup), matching: find.byType(Div));
    expect(tester.getSize(rows.first).height, 40);
    expect(tester.getTopLeft(find.byWidget(title).first).dx - tester.getTopLeft(rows.first).dx, 12);
    expect(tester.widget<Div>(rows.first).style?.onHover, isNull);
    expect(tester.widget<Div>(rows.last).style?.onHover, isNotNull);
    expect(tester.renderObject<RenderDiv>(rows.last).committedResolvedStyle.box.bgColor, const Color(0xffe8efff));
  });

  testWidgets('空样式不补留白、箭头、分割线和行高，正文占满剩余宽度', (tester) async {
    const title = SizedBox(width: double.infinity, height: 18);
    const subtitle = SizedBox(width: 20, height: 12);
    await tester.pumpWidget(
      host(
        ListGroup(
          itemStyle: const .new(),
          children: [
            ListTile(title: title, subtitle: subtitle, selected: true, onTap: (_) {}),
            const ListTile(title: SizedBox(height: 8), disabled: true),
          ],
        ),
      ),
    );
    final row = tester.getRect(find.byType(ListTile).first);
    expect(row.size, const Size(240, 30));
    expect(tester.getRect(find.byWidget(title)), row.topLeft & const Size(240, 18));
    expect(tester.getBottomLeft(find.byWidget(subtitle)), row.bottomLeft);
    expect(tester.getSize(find.byType(ListGroup)).height, 38);
    expect(
      tester.widget<Div>(find.descendant(of: find.byType(ListTile).first, matching: find.byType(Div)).first).style,
      const Style(),
    );
    expect(find.byType(Icon), findsNothing);
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('组件槽位不再套空盒，重复的局部键仍按槽位隔离', (tester) async {
    const label = Div(child: '标题');
    const icon = SizedBox.square(dimension: 24);
    await tester.pumpWidget(host(const ListTile(leading: icon, title: label, subtitle: label, trailing: icon)));
    final nodes = find.descendant(of: find.byType(ListTile), matching: find.byType(Div));
    expect(nodes, findsNWidgets(3), reason: '行本身和两个文字槽位');
    expect(tester.getSize(find.byType(ListTile)).width, 240);

    const shared = ValueKey('slot');
    const keyed = SizedBox(key: shared, width: 32, height: 16);
    await tester.pumpWidget(host(const ListTile(leading: keyed, title: keyed, subtitle: keyed, trailing: keyed)));
    expect(find.byKey(shared), findsNWidgets(4));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ListTile)), const Size(240, 48));
  });

  testWidgets('列表组配置前缀对齐与分割线，单行可覆盖样式，分割线不占高度也不拦截点击', (tester) async {
    var taps = 0;
    const title = SizedBox(width: 20, height: 10);
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        host(
          Directionality(
            textDirection: direction,
            child: ListGroup(
              itemStyle: const Style(minHeight: 36, padding: EdgeInsets.symmetric(horizontal: 8)),
              leadingWidth: 24,
              spacing: 4,
              divider: const Padding(
                padding: EdgeInsetsDirectional.only(start: 36, end: 8),
                child: Divider(thickness: 2),
              ),
              children: [
                ListTile(title: title, leading: const SizedBox.square(dimension: 16), onTap: (_) => taps++),
                const ListTile(title: title, style: Style(minHeight: 44)),
              ],
            ),
          ),
        ),
      );
      final group = tester.getRect(find.byType(ListGroup));
      final line = tester.getRect(find.byType(Divider));
      double start(Rect rect) => direction == .ltr ? rect.left : rect.right;
      expect(group.height, 80);
      expect(line.bottom, group.top + 36);
      expect(line.width, 196);
      expect(start(tester.getRect(find.byWidget(title).first)), start(line));
      expect(
        start(tester.getRect(find.byWidget(title).last)),
        start(line) + (direction == .ltr ? -8 : 8),
        reason: '单行样式整份替换组样式，不继承组内边距，仍保留前缀槽和间距',
      );
      await tester.tapAt(line.center);
      await tester.pump();
    }
    expect(taps, 2);
  });

  testWidgets('内部按钮的指针和键盘激活不触发行，行本身支持 Enter 和空格', (tester) async {
    var taps = 0;
    var controls = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      host(
        TouchActionScope(
          child: ListTile(
            title: '标题',
            trailing: Button(focusNode: focus, onTap: (_) => controls++, child: '操作'),
            onTap: (_) => taps++,
          ),
        ),
      ),
    );
    expect(find.byType(TouchAction), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(taps, 2);
    await tester.tap(find.byType(Button));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(controls, 2);
    expect(taps, 2);
    await tester.tap(find.byType(ListTile));
    await tester.pump();
    expect(taps, 3);
  });

  testWidgets('外部装饰只为行本身提供按下反馈，不和行内控件重复响应', (tester) async {
    var presses = 0, taps = 0;
    final previous = Components.instance;
    addTearDown(() => Components.instance = previous);
    Components.instance = _DecoratedList(
      (item) => Padding(
        padding: const EdgeInsets.all(4),
        child: Div(
          semantics: item.semantics,
          event: item.event!.copyWith(
            onTapDown: (event) {
              item.event!.onTapDown!(event);
              if (!event.defaultPrevented) presses++;
            },
          ),
          child: item.child,
        ),
      ),
    );
    await tester.pumpWidget(
      host(
        ListTile(
          title: '分享',
          trailing: Button(onTap: (_) {}, child: '更多'),
          onTap: (_) => taps++,
        ),
      ),
    );
    await tester.tap(find.byType(Button));
    expect((presses, taps), (0, 0));
    await tester.tap(find.byType(ListTile));
    expect((presses, taps), (1, 1));
  });

  testWidgets('支持读屏点击，禁用后仍保留选中语义但不再激活', (tester) async {
    var taps = 0;
    Widget tile(bool disabled) => host(ListTile(title: '选中', selected: true, disabled: disabled, onTap: (_) => taps++));
    Semantics surface() => tester
        .widget<Div>(find.descendant(of: find.byType(ListTile).first, matching: find.byType(Div)).first)
        .semantics!;
    await tester.pumpWidget(tile(false));
    expect(surface().properties.button, isTrue);
    surface().properties.onTap!();
    expect(taps, 1);
    await tester.pumpWidget(tile(true));
    expect(surface().properties.enabled, isFalse);
    expect(surface().properties.selected, isTrue);
    expect(surface().properties.onTap, isNull);
    await tester.tap(find.byType(ListTile), warnIfMissed: false);
    expect(taps, 1);
  });
}

class const _DecoratedList(final Widget Function(Div) decorate) extends Components {
  @override
  ListTileState createListTileState() => _DecoratedTile(decorate);
}

class _DecoratedTile(final Widget Function(Div) decorate) extends ListTileState {
  @override
  Widget build(BuildContext context) =>
      buildListTile(style: const .new(), trailing: widget.trailing, itemBuilder: decorate);
}
