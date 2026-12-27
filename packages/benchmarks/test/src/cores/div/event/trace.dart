part of 'workload.dart';

/// 一份不可跨轮复用的输入。每次重新生成，避免复用已应答的信号或挂有详情的原始事件。
class EventTrace {
  EventTrace(EventScene scene, int id, int epoch, EventCalls calls, {int device = 1}) {
    const pt = point;
    const outside = Offset(-10, -10);
    Duration at(int ms) => Duration(milliseconds: epoch + ms);

    final mouse = switch (scene) {
      .mouseTap || .secondary || .hover || .wheel || .wheelConsumed => true,
      _ => false,
    };
    final kind = mouse
        ? PointerDeviceKind.mouse
        : (scene == .panZoom ? PointerDeviceKind.trackpad : PointerDeviceKind.touch);
    final a = TestPointer(id, kind, device, scene == .secondary ? kSecondaryMouseButton : kPrimaryButton);
    final b = TestPointer(id + 1, .touch, device + 1);
    if (mouse) add = a.addPointer(location: scene == .hover ? outside : pt, timeStamp: at(0));

    switch (scene) {
      case .tap || .tap10 || .tapPhases || .mouseTap || .secondary || .longPress || .cancel:
        final ms = scene == .longPress ? 501 : 16;
        start.add(a.down(pt, timeStamp: at(0)));
        gap = Duration(milliseconds: ms);
        end.add(scene == .cancel ? a.cancel(timeStamp: at(ms)) : a.up(timeStamp: at(ms)));
      case .tapExit:
        // 120×120 盒内按下，两侧越过相同距离阈值并移出盒子，不以物理 Cancel 替代手势取消。
        start.add(a.down(pt, timeStamp: at(0)));
        gap = const Duration(milliseconds: 8);
        afterGap = a.move(const Offset(140, 100), timeStamp: at(8));
        end.add(a.up(timeStamp: at(16)));
      case .doubleTap:
        start.add(a.down(pt, timeStamp: at(0)));
        gap = const Duration(milliseconds: 16);
        afterGap = a.up(timeStamp: at(16));
        secondDown = b.down(pt, timeStamp: at(96));
        end.add(b.up(timeStamp: at(112)));
      case .raw ||
          .raw10 ||
          .raw100 ||
          .rawLeaf10 ||
          .rawLeaf100 ||
          .horizontal ||
          .horizontalCancel ||
          .vertical ||
          .verticalCancel ||
          .tapDrag ||
          .pan ||
          .panCancel:
        Offset offset(double d) => switch (scene) {
          .vertical || .verticalCancel || .tapDrag => Offset(0, d),
          .pan || .panCancel => Offset(d, d),
          _ => Offset(d, 0),
        };
        start.add(a.down(pt, timeStamp: at(0)));
        // 下压和越阈值的首移合在一个输入批次；首移只用于起拖，不进入稳定段。
        if (scene == .tapDrag) {
          // 两个候选等到移动才决胜，单独测试按下和移动分属不同输入批次的情形。
          gap = const Duration(milliseconds: 8);
          afterGap = a.move(pt + offset(40), timeStamp: at(8));
        } else if (!scene.rawPointer) {
          start.add(a.move(pt + offset(40), timeStamp: at(8)));
        }
        for (var i = 1; i <= moves; i++) {
          updates.add(a.move(pt + offset((scene.rawPointer ? 0 : 40) + 2.0 * i), timeStamp: at(8 + i * 8)));
        }
        end.add(scene.dragCancel ? a.cancel(timeStamp: at(528)) : a.up(timeStamp: at(528)));
      case .pinch || .twoPan:
        start.add(a.down(pt, timeStamp: at(0)));
        start.add(b.down(const Offset(200, 100), timeStamp: at(4)));
        start.add(b.move(const Offset(240, 100), timeStamp: at(8)));
        for (var i = 1; i <= moves; i++) {
          final t = at(8 + i * 8);
          if (scene == .twoPan) {
            final x = (i + 1) ~/ 2 * 2.0;
            updates.add(
              i.isOdd ? a.move(Offset(100 + x, 100), timeStamp: t) : b.move(Offset(240 + x, 100), timeStamp: t),
            );
          } else {
            updates.add(b.move(Offset(240 + 2.0 * i, 100), timeStamp: t));
          }
        }
        end.add(b.up(timeStamp: at(528)));
        end.add(a.up(timeStamp: at(532)));
      case .rotation:
        // 先沿同一直线张开，双方都以距离 140、转角 0 起步。随后保持两指间距，
        // 固定首指，次指转过 60°；两种角度定义均不跨越 ±π 分支。
        const pivot = Offset(240, 160);
        start.add(a.down(pivot, timeStamp: at(0)));
        start.add(b.down(pivot + const Offset(0, 100), timeStamp: at(4)));
        start.add(b.move(pivot + const Offset(0, 140), timeStamp: at(8)));
        for (var i = 1; i <= moves; i++) {
          final angle = turn * i / moves;
          final arm = Offset(-140 * math.sin(angle), 140 * math.cos(angle));
          updates.add(b.move(pivot + arm, timeStamp: at(8 + i * 8)));
        }
        end.add(b.up(timeStamp: at(528)));
        end.add(a.up(timeStamp: at(532)));
      case .panZoom:
        start.add(a.panZoomStart(pt, timeStamp: at(0)));
        for (var i = 1; i <= moves; i++) {
          updates.add(a.panZoomUpdate(pt, pan: Offset(i * 2.0, 0), scale: 1 + i / moves, timeStamp: at(8 * i)));
        }
        end.add(a.panZoomEnd(timeStamp: at(520)));
      case .hover:
        start.add(a.hover(pt, timeStamp: at(0)));
        for (var i = 1; i <= moves; i++) {
          updates.add(a.hover(pt + Offset(i * 2.0, 0), timeStamp: at(i * 8)));
        }
        end.add(a.hover(outside, timeStamp: at(520)));
      case .wheel || .wheelConsumed:
        for (var i = 1; i <= moves; i++) {
          updates.add(a.scroll(const Offset(0, 20), timeStamp: at(i * 8), onRespond: calls.reply));
        }
    }
    if (mouse) remove = a.removePointer(timeStamp: at(540));
  }

  static const moves = 64;
  static const point = Offset(100, 100);
  static const turn = math.pi / 3;
  final start = <PointerEvent>[];
  final updates = <PointerEvent>[];
  final end = <PointerEvent>[];
  PointerAddedEvent? add;
  PointerRemovedEvent? remove;
  PointerEvent? afterGap;
  PointerDownEvent? secondDown;
  Duration? gap;
}
