import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  const mobile = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  const desktop = TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux});

  Widget app({required Widget home}) {
    Components.instance = const AndroidComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xff000000),
        builder: (_, _) => Overlay.wrap(child: home),
      ),
    );
  }

  testWidgets('移动端默认缩放淡入、淡出，允许逐实例替换', (tester) async {
    Future<PopupTransition?> transition([PopupTransition? override]) async {
      await tester.pumpWidget(
        app(
          home: AndroidContextMenu(transition: override, child: const Div()),
        ),
      );
      return tester.widget<Popup>(find.byType(Popup)).transition;
    }

    final initial = await transition();
    expect(initial?.duration, const Duration(milliseconds: 260));
    expect(initial?.reverseDuration, const Duration(milliseconds: 200));
    final slide = PopupTransition.slide();
    expect(await transition(slide), same(slide));
    expect((await transition())?.duration, initial?.duration);
  }, variant: mobile);

  const panel = ValueKey('panel');
  const trigger = Div(style: Style(width: 40, height: 32));
  const box = Div(key: panel, style: Style(width: 180, height: 100));
  final finder = find.byKey(panel);

  testWidgets('桌面端从指针位置轻微放大，进场中和进场后关闭都不留退场帧', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      app(
        home: AndroidContextMenu(popupKey: key, builder: (_) => box, child: trigger),
      ),
    );
    final popup = key.currentState!;
    final transition = popup.widget.transition!;
    expect(transition.duration, const Duration(milliseconds: 130));
    expect(transition.reverseDuration, Duration.zero);
    const position = Offset(100, 100);
    double width() => tester.getBottomRight(finder).dx - tester.getTopLeft(finder).dx;
    for (final finish in [false, true]) {
      popup.open(position: position);
      await tester.pump();
      await tester.pump(transition.duration ~/ 2);
      expect(tester.getTopLeft(finder), offsetMoreOrLessEquals(position));
      expect(width(), inExclusiveRange(180 * .97, 180));
      if (finish) {
        await tester.pumpAndSettle();
        expect(width(), 180);
      }
      popup.close();
      expect(popup.animation, isNull);
      await tester.pump();
      expect(finder, findsNothing);
    }
  }, variant: desktop);

  testWidgets('桌面菜单执行命令后立即关闭，不覆盖命令主动请求的新焦点', (tester) async {
    final previous = FocusNode(), target = FocusNode();
    addTearDown(previous.dispose);
    addTearDown(target.dispose);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      app(
        home: AndroidContextMenu(
          popupKey: key,
          menus: [MenuItem(title: '重命名', onPressed: target.requestFocus)],
          child: Column(
            children: [
              Focus(focusNode: previous, autofocus: true, child: trigger),
              Focus(focusNode: target, child: trigger),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(previous.hasPrimaryFocus, isTrue);
    key.currentState!.open(position: const Offset(100, 100));
    await tester.pumpAndSettle();
    expect(previous.hasFocus, isFalse);
    await tester.tap(find.byWidgetPredicate((w) => w is Text && w.data == '重命名'));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(target.hasPrimaryFocus, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('点击命令后焦点随菜单淡出，退场中不再响应键盘，移除才归还焦点', (tester) async {
    final previous = FocusNode();
    addTearDown(previous.dispose);
    final key = GlobalKey<PopupState>();
    var calls = 0;
    await tester.pumpWidget(
      app(
        home: AndroidContextMenu(
          popupKey: key,
          menus: [
            MenuItem(title: '打开', onPressed: () => calls++),
            const MenuItem(title: '其他'),
          ],
          child: Focus(focusNode: previous, autofocus: true, child: trigger),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final popup = key.currentState!;
    popup.open(position: const Offset(100, 100));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    final position = tester.getCenter(find.byWidgetPredicate((w) => w is Text && w.data == '打开'));
    await mouse.moveTo(position);
    await tester.pumpAndSettle();
    final row = FocusManager.instance.primaryFocus!;
    expect(row.context!.widget, isA<Div>());
    await mouse.down(position);
    await mouse.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(popup.isOpen, isFalse);
    expect(row.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(row.hasPrimaryFocus, isTrue);
    expect(calls, 1);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
    expect(previous.hasPrimaryFocus, isTrue);
  }, variant: mobile);

  testWidgets('退场中重开仍能使用键盘并归还原焦点，主动移焦后不再抢回', (tester) async {
    final previous = FocusNode(), other = FocusNode();
    addTearDown(previous.dispose);
    addTearDown(other.dispose);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      app(
        home: AndroidContextMenu(
          popupKey: key,
          menus: const [MenuItem(title: '打开')],
          child: Column(
            children: [
              Focus(focusNode: previous, autofocus: true, child: trigger),
              Focus(focusNode: other, child: trigger),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final popup = key.currentState!;
    Future<void> dismiss() async {
      popup.open(position: const Offset(120, 120));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(popup.isOpen, isFalse);
      expect(previous.hasFocus, isFalse);
    }

    await dismiss();
    await dismiss();
    await tester.pumpAndSettle();
    expect(previous.hasPrimaryFocus, isTrue);

    await dismiss();
    other.requestFocus();
    await tester.pumpAndSettle();
    expect(other.hasPrimaryFocus, isTrue);
  }, variant: mobile);

  testWidgets('移动端指针按两轴翻转，缩放固定在靠近触发点的角，原始坐标不含偏移', (tester) async {
    final key = GlobalKey<PopupState>();
    const shift = Offset(2, 3);
    await tester.pumpWidget(
      app(
        home: AndroidContextMenu(popupKey: key, offset: shift, builder: (_) => box, child: trigger),
      ),
    );
    for (final (point, origin) in const [
      (Offset(20, 20), Alignment.topLeft),
      (Offset(780, 20), Alignment.topRight),
      (Offset(20, 580), Alignment.bottomLeft),
      (Offset(780, 580), Alignment.bottomRight),
    ]) {
      key.currentState!.open(position: point);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final context = tester.element(finder);
      final geometry = Popup.of(context).geometry!;
      expect(Popup.of(context).position, point);
      expect(geometry.origin, origin);
      expect(geometry.anchorRect, point & Size.zero);
      final frame = Rect.fromPoints(tester.getTopLeft(finder), tester.getBottomRight(finder));
      expect(frame.width, inExclusiveRange(0, 180));
      expect(
        origin.withinRect(frame),
        offsetMoreOrLessEquals(point - Offset(origin.x * shift.dx, origin.y * shift.dy)),
      );
      key.currentState!.close(immediate: true);
      await tester.pump();
    }
  }, variant: mobile);

  testWidgets('等比缩放中途关闭停在当前尺寸，退场只改变透明度', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      app(
        home: AndroidContextMenu(popupKey: key, builder: (_) => box, child: trigger),
      ),
    );
    final popup = key.currentState!;
    popup.open(position: const Offset(100, 100));
    await tester.pump();
    Rect frame() => Rect.fromPoints(tester.getTopLeft(finder), tester.getBottomRight(finder));
    await tester.pump(const Duration(milliseconds: 150));
    final mid = frame();
    expect(mid.width, inExclusiveRange(0, 180));
    expect(mid.width / mid.height, closeTo(1.8, .001));
    popup.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(frame(), mid);
    await tester.pumpAndSettle();
    expect(finder, findsNothing);
  }, variant: mobile);
}
