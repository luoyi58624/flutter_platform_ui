import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  late GlobalKey<WinZoomViewState> key;
  final changes = <double>[];
  const picture = ValueKey('picture');
  Widget host({double width = 400, double height = 300, Size content = const Size(1600, 900), double max = 16}) =>
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: width,
            height: height,
            child: WinZoomView(
              key: key,
              contentSize: content,
              maxZoom: max,
              onZoomChanged: changes.add,
              child: const ColoredBox(key: picture, color: Color(0xff224466)),
            ),
          ),
        ),
      );
  setUp(() {
    key = GlobalKey();
    changes.clear();
  });
  testWidgets('按原图比例适应，滚轮保持光标下的局部像素，拖动不露出图外空白', (t) async {
    await t.pumpWidget(host());
    final image = find.byKey(picture);
    final state = key.currentState!;
    expect(state.actualZoom, 4);
    expect(t.getSize(image), const Size(400, 225));
    const focal = Offset(500, 300);
    Offset point() => t.renderObject<RenderBox>(image).globalToLocal(focal);
    final before = point();
    await t.sendEventToBinding(const PointerScrollEvent(position: focal, scrollDelta: Offset(0, -120)));
    await t.pump();
    expect(state.zoom, greaterThan(1));
    expect((point() - before).distance, lessThan(.01));
    expect(changes, hasLength(1));
    await t.dragFrom(focal, const Offset(800, 850), kind: PointerDeviceKind.mouse);
    await t.pump();
    expect(t.getTopLeft(image).dx, closeTo(200, .01));
    expect(t.getTopLeft(image).dy, closeTo(150, .01));
    expect(changes, hasLength(1));
    state.reset();
    await t.pumpAndSettle();
    expect(changes.last, 1);
    expect(t.getCenter(image), const Offset(400, 300));
  });

  testWidgets('小图不放大填满视口，换走旧视口后的工具栏操作失效', (t) async {
    await t.pumpWidget(host(content: const .new(80, 60)));
    expect(t.getSize(find.byKey(picture)), const Size(80, 60));
    final old = key.currentState!;
    await t.pumpWidget(const SizedBox.shrink());
    old.zoomTo(3);
    expect(changes, isEmpty);
  });

  testWidgets('放大后按住画布平移，取消在原处恢复抓取光标', (t) async {
    await t.pumpWidget(host());
    key.currentState!.zoomTo(2);
    await t.pump();
    final mouse = await t.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    final tracker = t.binding.mouseTracker;
    const center = Offset(400, 300);
    await mouse.addPointer(location: center);
    await t.pump();
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.grab);
    await mouse.down(center);
    await mouse.moveBy(const .new(60, 0));
    await t.pump(kDoubleTapMinTime);
    expect(tracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
    await mouse.cancel();
    await t.pump();
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.grab);
  });

  testWidgets('双指缩放不偷走中点，剩下一根手指时接续平移', (t) async {
    await t.pumpWidget(host());
    final first = await t.startGesture(const Offset(360, 300));
    final second = await t.startGesture(const Offset(440, 300));
    await first.moveBy(const Offset(-35, 0));
    await second.moveBy(const Offset(35, 0));
    await first.moveBy(const Offset(-50, 0));
    await second.moveBy(const Offset(50, 0));
    await t.pump();
    expect(key.currentState!.zoom, greaterThan(1));
    final before = t.getCenter(find.byKey(picture));
    await first.up();
    await second.moveBy(const Offset(-45, 0));
    await second.moveBy(const Offset(-32, 0));
    await second.up();
    await t.pumpAndSettle();
    final after = t.getCenter(find.byKey(picture));
    expect(after.dx, lessThan(before.dx));
    expect(after.dy, closeTo(before.dy, .01));
  });

  testWidgets('原大与适应双击切换，改变视口和缩放上限时仍受边界约束', (t) async {
    await t.pumpWidget(host());
    final image = find.byKey(picture);
    final state = key.currentState!;
    Future<void> twice(double expected, PointerDeviceKind kind) async {
      final count = changes.length;
      await t.tapAt(const .new(400, 300), kind: kind);
      await t.pump(const .new(milliseconds: 70));
      expect(changes, hasLength(count));
      final second = await t.startGesture(const .new(400, 300), kind: kind);
      expect(state.zoom, expected);
      expect(changes, hasLength(count + 1));
      await second.up();
      await t.pumpAndSettle();
      expect(changes, hasLength(count + 1));
    }

    await twice(4, .mouse);
    expect(state.zoom, 4);
    await t.pumpWidget(host(width: 200, height: 200, max: 3));
    expect(state.zoom, 3);
    expect(t.getCenter(image), const Offset(400, 300));
    await t.pump(const Duration(milliseconds: 400));
    await twice(1, .touch);
    expect(state.zoom, 1);
    await t.pumpWidget(host(content: const Size(80, 90)));
    expect(t.getSize(image), const Size(80, 90));
    state.zoomTo(double.nan);
    expect(state.zoom, 1);
    state.zoomTo(40);
    expect(state.zoom, 16);
    await t.pumpWidget(host(width: 0, height: 0));
    expect(t.takeException(), isNull);
  });
}
