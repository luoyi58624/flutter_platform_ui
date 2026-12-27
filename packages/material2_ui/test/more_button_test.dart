import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as flutter show BoxDecoration, DecoratedBox, Opacity;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  Widget host(Widget child, {TextDirection direction = .ltr}) => WidgetsApp(
    color: const Color(0xffffffff),
    pageRouteBuilder: <T>(settings, builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: Directionality(
      textDirection: direction,
      child: Center(child: child),
    ),
  );

  const panel = SizedBox(width: 180, height: 100);
  final content = find.byWidget(panel);
  final button = find.byType(M2IconButton);

  testWidgets('更多菜单沿文字方向的末端对齐，从测量到退场保留同一个内容元素', (tester) async {
    for (final direction in TextDirection.values) {
      final elements = <BuildContext>{};
      await tester.pumpWidget(
        host(
          M2MoreButton(
            tooltip: '更多',
            builder: (context) {
              elements.add(context);
              return panel;
            },
          ),
          direction: direction,
        ),
      );
      expect(tester.widget<Tooltip>(find.byType(Tooltip)).message, '更多');
      final anchor = tester.getRect(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      final rect = tester.getRect(content);
      expect(rect.top, anchor.top + 4);
      if (direction == .rtl) {
        expect(rect.left, anchor.left);
      } else {
        expect(rect.right, anchor.right);
      }
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      expect(elements, hasLength(1));
      expect(content, findsNothing);
    }
  });

  testWidgets('长按三点按钮只显示提示，点击才打开菜单', (tester) async {
    await tester.pumpWidget(host(M2MoreButton(tooltip: '更多', builder: (_) => panel)));
    final message = find.byWidgetPredicate((w) => w is Div && w.child == '更多');
    await tester.longPress(button);
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(content, findsNothing);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    expect(content, findsOneWidget);
  });

  testWidgets('默认三点按钮通过键盘打开菜单，Escape 关闭', (tester) async {
    await tester.pumpWidget(host(M2MoreButton(tooltip: '更多', builder: (_) => panel)));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(content, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(content, findsNothing);
  });

  testWidgets('自定义触发区域不插入默认按钮，展开中途关闭时保持已展开的范围并淡出', (tester) async {
    const target = Div(style: Style(width: 48, height: 48, bgColor: Color(0xff333333)));
    await tester.pumpWidget(host(M2MoreButton(builder: (_) => panel, child: target)));
    expect(button, findsNothing);
    await tester.tap(find.byWidget(target));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final shadow = find.byWidgetPredicate(
      (w) =>
          w is flutter.DecoratedBox &&
          w.decoration is flutter.BoxDecoration &&
          ((w.decoration as flutter.BoxDecoration).boxShadow?.isNotEmpty ?? false),
    );
    final rect = tester.getRect(shadow);
    expect(rect.width, inExclusiveRange(48, 180));
    expect(rect.height, inExclusiveRange(48, 100));
    await tester.tapAt(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getRect(shadow), rect);
    final fade = find.ancestor(of: shadow, matching: find.byType(flutter.Opacity));
    expect(tester.widget<flutter.Opacity>(fade.first).opacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(content, findsNothing);
  });
}
