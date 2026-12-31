import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

const panel = ValueKey('popup-panel');

void main() {
  testWidgets('元素弹窗跟随打开中的锚点，退场保留最后位置，重开再读取新位置和方位', (tester) async {
    final key = GlobalKey<PopupState>();
    Widget page(double top, {PopupPlacement placement = .bottomStart}) => ElTestApp(
      home: Stack(
        children: [
          Positioned(
            left: 200,
            top: top,
            child: Popup(
              key: key,
              placement: placement,
              overlapTarget: true,
              transition: const .slide(distance: 0, duration: .new(milliseconds: 160)),
              builder: (_) => const Div(
                key: panel,
                style: .new(width: 168, height: 112, bgColor: .new(0xffffffff)),
              ),
              child: const SizedBox.square(dimension: 48),
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(page(100));
    final popup = key.currentState!..open();
    await tester.pumpAndSettle();
    expect(popup.geometry!.anchorRect.top, 100);
    await tester.pumpWidget(page(160));
    final last = popup.geometry!;
    expect(last.anchorRect.top, 160);
    expect(find.byKey(panel).hitTestable(), findsOneWidget);
    final bounds = tester.getRect(find.byKey(panel));

    popup.close();
    await tester.pumpWidget(page(232));
    expect(popup.geometry, last);
    expect(find.byKey(panel).hitTestable(), findsNothing);
    await tester.pump(const .new(milliseconds: 60));
    await tester.pumpWidget(page(280, placement: .topEnd));
    expect(popup.geometry, last);
    expect(tester.getRect(find.byKey(panel)), bounds);

    popup.open();
    await tester.pumpAndSettle();
    expect(popup.geometry!.anchorRect.top, 280);
    expect(popup.geometry!.direction, AxisDirection.up);
    expect(find.byKey(panel).hitTestable(), findsOneWidget);
  });

  testWidgets('元素和指针分开配置退场时长，已打开的面板响应配置更新', (tester) async {
    for (final pointer in [false, true]) {
      final key = GlobalKey<PopupState>();
      const duration = Duration(milliseconds: 100);
      const child = Div(style: Style(width: 80, height: 40));
      Widget content(BuildContext context) => const Div(key: panel, style: Style(width: 100, height: 60));
      Widget host(Duration? reverse) => ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: pointer
              ? Popup.pointer(
                  key: key,
                  transition: PopupTransition.slide(duration: duration, reverseDuration: reverse),
                  viewportPadding: const EdgeInsets.only(left: 24, top: 30),
                  builder: content,
                  child: child,
                )
              : Popup(
                  key: key,
                  transition: PopupTransition.slide(duration: duration, reverseDuration: reverse),
                  builder: content,
                  child: child,
                ),
        ),
      );
      await tester.pumpWidget(host(null));
      key.currentState!.open(position: pointer ? Offset.zero : null);
      await tester.pump();
      await tester.pump(duration);
      final stack = tester.element(find.byKey(panel)).findAncestorWidgetOfExactType<Stack>();
      expect(stack?.fit, StackFit.expand, reason: '元素和指针两种锚点均使用内核 Stack');
      expect(stack?.clipBehavior, Clip.hardEdge);
      if (pointer) {
        expect(tester.getTopLeft(find.byKey(panel)), const Offset(24, 30));
      }
      await tester.pumpWidget(host(const Duration(milliseconds: 250)));
      key.currentState!.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 249));
      expect(find.byKey(panel), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      expect(find.byKey(panel), findsNothing);
    }
  });

  testWidgets('元素和指针弹窗仅在面板中提供 State，目标通过 key 操作', (tester) async {
    for (final pointer in [false, true]) {
      final key = GlobalKey<PopupState>();
      PopupState? fromPanel;
      Widget content(BuildContext context) {
        fromPanel = Popup.of(context);
        return Div(
          event: Event(onTap: (_) => Popup.of(context).close()),
          child: const Div(key: panel, style: Style(width: 100, height: 60)),
        );
      }

      final child = Builder(
        builder: (context) {
          expect(Popup.maybeOf(context), isNull);
          expect(Popup.watch(context)?.animation, isNull);
          return const Div(style: Style(width: 100, height: 30));
        },
      );
      await tester.pumpWidget(
        ElTestApp(
          home: Div(
            style: Style(alignment: Alignment.center),
            child: pointer
                ? Popup.pointer(key: key, triggers: const {}, builder: content, child: child)
                : Popup(key: key, builder: content, child: child),
          ),
        ),
      );
      key.currentState!.open(position: pointer ? const Offset(200, 200) : null);
      await tester.pump();
      expect(fromPanel, same(key.currentState));
      expect(Popup.of(tester.element(find.byKey(panel))).animation, isNotNull);
      await tester.tapAt(tester.getCenter(find.byKey(panel)));
      await tester.pump();
      expect(key.currentState!.isOpen, isFalse);
      expect(find.byKey(panel), findsNothing);
    }
  });

  testWidgets('混合嵌套时 of 返回最近弹窗，关闭子层不关闭根层，根关闭释放子层', (tester) async {
    final root = GlobalKey<PopupState>(), nested = GlobalKey<PopupState>();
    PopupState? nearest;
    var calls = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup.pointer(
            key: root,
            triggers: const {},
            builder: (_) => Popup(
              key: nested,
              builder: (context) {
                nearest = Popup.of(context);
                return Div(
                  event: Event(onTap: (_) => calls++),
                  child: const Div(key: panel, style: Style(width: 80, height: 40)),
                );
              },
              child: const Div(style: Style(width: 100, height: 30)),
            ),
            child: const Div(style: Style(width: 100, height: 30)),
          ),
        ),
      ),
    );
    root.currentState!.open(position: const Offset(200, 200));
    await tester.pump();
    nested.currentState!.open();
    await tester.pump();
    expect(nearest, same(nested.currentState));
    await tester.tapAt(tester.getCenter(find.byKey(panel)));
    await tester.pump();
    expect(calls, 1);
    expect(root.currentState!.isOpen, isTrue);
    expect(nested.currentState!.isOpen, isTrue);
    nearest!.close();
    await tester.pump();
    expect(root.currentState!.isOpen, isTrue);
    expect(find.byKey(panel), findsNothing);
    nested.currentState!.open();
    await tester.pump();
    root.currentState!.close();
    await tester.pump();
    expect(find.byKey(panel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('同一个 key 切换构造时清除旧模式的浮层、计时器和外部关闭监听', (tester) async {
    final key = GlobalKey<PopupState>();
    Widget host(bool pointer) => ElTestApp(
      home: Div(
        style: Style(alignment: Alignment.topLeft),
        child: pointer
            ? Popup.pointer(
                key: key,
                triggers: const {PopupTrigger.hover},
                builder: (_) => const Div(key: panel, style: Style(width: 80, height: 40)),
                child: const Div(style: Style(width: 100, height: 30)),
              )
            : Popup(
                key: key,
                builder: (_) => const Div(key: panel, style: Style(width: 80, height: 40)),
                child: const Div(style: Style(width: 100, height: 30)),
              ),
      ),
    );
    await tester.pumpWidget(host(true));
    final original = key.currentState;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(700, 500));
    await mouse.moveTo(const Offset(20, 15));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(host(false));
    expect(key.currentState, same(original));
    await tester.pump(const Duration(milliseconds: 300));
    expect(key.currentState!.isOpen, isFalse);
    key.currentState!.open();
    await tester.pump();
    await tester.sendEventToBinding(const PointerScrollEvent(position: Offset(700, 500), scrollDelta: Offset(0, 10)));
    await tester.tapAt(const Offset(700, 500));
    await tester.pump();
    expect(key.currentState!.isOpen, isTrue);
    await tester.pumpWidget(host(true));
    expect(key.currentState!.isOpen, isFalse);
    key.currentState!.open(position: const Offset(200, 200));
    await tester.pump();
    await tester.tapAt(const Offset(700, 500));
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    await mouse.removePointer();
  });

  testWidgets('指针坐标改变时旧内容在原处退场，新内容从头进入且只执行当前面板动作', (tester) async {
    final key = GlobalKey<PopupState>();
    var version = 0, calls = 0;
    Widget host() {
      final current = version;
      return ElTestApp(
        home: Popup.pointer(
          key: key,
          triggers: const {},
          transition: const .slide(distance: 0, duration: Duration(milliseconds: 100)),
          builder: (_) => Div(
            event: Event(onTap: (_) => calls++),
            child: Div(key: ValueKey(current), style: Style(width: 80, height: 40)),
          ),
          child: const Div(style: Style(width: 100, height: 30)),
        ),
      );
    }

    await tester.pumpWidget(host());
    key.currentState!.open(position: const Offset(200, 200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 101));
    version = 1;
    // 与事件回调一致：先请求新坐标，父级随后重建，把新数据交给新面板。
    key.currentState!.open(position: const Offset(400, 300));
    await tester.pumpWidget(host());
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))), const Offset(200, 200));
    expect(tester.getTopLeft(find.byKey(const ValueKey(1))), const Offset(400, 300));
    await tester.tapAt(const Offset(420, 320));
    await tester.pump();
    expect(calls, 1);
    await tester.pump(const Duration(milliseconds: 101));
    expect(find.byKey(const ValueKey(0)), findsNothing);
    expect(find.byKey(const ValueKey(1)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('打开的子弹窗重挂到另一父层后，关闭关系跟随新父层', (tester) async {
    final first = GlobalKey<PopupState>(), second = GlobalKey<PopupState>(), child = GlobalKey<PopupState>();
    late StateSetter update;
    var inSecond = false;
    final content = Popup(
      key: child,
      builder: (_) => const Div(key: panel, style: Style(width: 80, height: 40)),
      child: const Div(style: Style(width: 100, height: 30)),
    );
    await tester.pumpWidget(
      ElTestApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final entry in [(first, false), (second, true)])
                  Popup(
                    key: entry.$1,
                    builder: (_) =>
                        Div(style: Style(width: 180, height: 80), child: inSecond == entry.$2 ? content : const Div()),
                    child: const Div(style: Style(width: 100, height: 30)),
                  ),
              ],
            );
          },
        ),
      ),
    );
    first.currentState!.open();
    second.currentState!.open();
    await tester.pump();
    child.currentState!.open();
    await tester.pump();
    final original = child.currentState;
    update(() => inSecond = true);
    await tester.pump();
    expect(child.currentState, same(original));
    first.currentState!.close();
    await tester.pump();
    expect(child.currentState!.isOpen, isTrue);
    expect(find.byKey(panel), findsOneWidget);
    second.currentState!.close();
    await tester.pump();
    expect(find.byKey(panel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('指针模式主动打开必须提供坐标，缺失时不创建浮层', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Popup.pointer(
          key: key,
          triggers: const {},
          builder: (_) => const Div(key: panel, style: Style(width: 80, height: 40)),
          child: const Div(style: Style(width: 100, height: 30)),
        ),
      ),
    );
    expect(() => key.currentState!.open(), throwsArgumentError);
    expect(key.currentState!.isOpen, isFalse);
    expect(find.byKey(panel), findsNothing);
  });

  testWidgets('触控板在指针弹窗内开始滚动时保持打开，在外部开始滚动时关闭', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: Color(0xffffffff),
        builder: (context, child) => Overlay.wrap(
          child: Popup.pointer(
            key: popup,
            builder: (_) => Div(style: Style(width: 100, height: 100)),
            child: Div(
              style: Style(width: '100%', height: '100%'),
            ),
          ),
        ),
      ),
    );
    popup.currentState!.open(position: Offset(20, 20));
    await tester.pumpAndSettle();
    final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await pad.panZoomStart(Offset(50, 50));
    await pad.panZoomEnd();
    await tester.pumpAndSettle();
    expect(popup.currentState!.isOpen, isTrue);
    await pad.panZoomStart(Offset(200, 200));
    await pad.panZoomEnd();
    await tester.pumpAndSettle();
    expect(popup.currentState!.isOpen, isFalse);
  });

  testWidgets('指针弹窗按两轴的展开方向偏移，锚点始终是原始指针坐标', (tester) async {
    final popup = GlobalKey<PopupState>();
    const panel = ValueKey('panel');
    Future<void> mount(Offset offset) => tester.pumpWidget(
      WidgetsApp(
        color: Color(0xffffffff),
        builder: (context, child) => Overlay.wrap(
          child: Popup.pointer(
            key: popup,
            offset: offset,
            builder: (_) => Div(key: panel, style: Style(width: 100, height: 50)),
            child: Div(
              style: Style(width: '100%', height: '100%'),
            ),
          ),
        ),
      ),
    );

    Future<Rect> showAt(Offset point) async {
      popup.currentState!.open(position: point);
      await tester.pumpAndSettle();
      expect(popup.currentState!.geometry!.anchorRect, point & Size.zero);
      return tester.getRect(find.byKey(panel));
    }

    await mount(Offset(6, 4));
    expect((await showAt(Offset(10, 10))).topLeft, Offset(16, 14));
    expect((await showAt(Offset(790, 10))).topRight, Offset(784, 14));
    expect((await showAt(Offset(10, 590))).bottomLeft, Offset(16, 586));
    expect((await showAt(Offset(790, 590))).bottomRight, Offset(784, 586));
    // 默认测试视口为 800 × 600，偏移也要计入能否放下的判断。
    expect((await showAt(Offset(694, 546))).topLeft, Offset(700, 550));
    expect((await showAt(Offset(695, 547))).bottomRight, Offset(689, 543));

    await mount(Offset(-6, -4));
    expect(tester.getRect(find.byKey(panel)).topLeft, Offset(689, 543));
    expect((await showAt(Offset(790, 590))).bottomRight, Offset(796, 594));
    expect((await showAt(Offset(10, 10))).topLeft, Offset(4, 6));
  });

  testWidgets('元素弹窗翻到左侧时仅反转水平偏移', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: Color(0xffffffff),
        builder: (context, child) => Overlay.wrap(
          child: Div(
            style: Style(alignment: Alignment.centerRight),
            child: Popup(
              key: popup,
              placement: .rightStart,
              offset: Offset(6, 4),
              builder: (_) => Div(style: Style(width: 100, height: 50)),
              child: Div(style: Style(width: 40, height: 40)),
            ),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pumpAndSettle();
    final geometry = popup.currentState!.geometry!;
    expect(geometry.direction, AxisDirection.left);
    expect(geometry.panelRect.topRight, geometry.anchorRect.topLeft + Offset(-6, 4));
  });

  testWidgets('右键弹层始终挂在独立的语义锚点下，关闭后不残留节点', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: Color(0xffffffff),
        builder: (context, child) => Overlay.wrap(
          child: Popup.pointer(
            key: popup,
            triggers: {PopupTrigger.rightClick},
            builder: (_) => Text('菜单内容'),
            child: Div(
              style: Style(bgColor: Color(0xffffffff), alignment: .center),
              child: Text('触发区域'),
            ),
          ),
        ),
      ),
    );

    // OverlayPortal 的锚点不能与触发器合并，Windows 依靠它挂接弹层语义。
    final trigger = tester.getSemantics(find.byType(Div).first);
    final label = tester.getSemantics(find.byType(Text));
    final anchor = label.traversalParent!;
    expect(anchor, isNot(same(trigger)));
    expect(anchor.traversalParentIdentifier, isNotNull);

    for (final position in [Offset(50, 50), Offset(750, 550)]) {
      await tester.tapAt(position, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      final content = find.byWidgetPredicate((w) => w is Text && w.data == '菜单内容');
      SemanticsNode? node = tester.getSemantics(content);
      while (node != null && node.traversalChildIdentifier == null) {
        node = node.parent;
      }
      expect(node?.traversalParent, same(anchor));
      expect(node?.traversalChildIdentifier, anchor.traversalParentIdentifier);
    }
    popup.currentState!.close();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('菜单内容'), findsNothing);
    expect(label.traversalParent, same(anchor));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
