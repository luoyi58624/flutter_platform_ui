import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, EventEngin, RenderDiv;
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderConstrainedBox, RenderPointerListener;
import 'package:flutter/widgets.dart' as native show Align, GestureDetector, Listener, MouseRegion, SizedBox;
import 'package:flutter_test/flutter_test.dart' show TestPointer;

part 'targets.dart';
part 'trace.dart';

/// 单击类按一次完整交互计时；连续类另测起手后的稳定输入。
enum EventScene {
  tap,
  tapPhases,
  mouseTap,
  secondary,
  doubleTap,
  longPress,
  cancel,
  tap10,
  tapExit,
  raw,
  raw10,
  horizontal,
  vertical,
  tapDrag,
  pan,
  pinch,
  panZoom,
  hover,
  wheel,
  raw100,
  rawLeaf10,
  rawLeaf100,
  rotation,
  horizontalCancel,
  verticalCancel,
  panCancel,
  twoPan,
  wheelConsumed;

  bool get continuous => index >= raw.index;
  bool get rawPointer => this == raw || depth > 1 && this != tap10;
  bool get wheelInput => this == wheel || this == wheelConsumed;
  int get depth => switch (this) {
    raw10 || rawLeaf10 || tap10 => 10,
    raw100 || rawLeaf100 => 100,
    _ => 1,
  };
  int get listeners => this == rawLeaf10 || this == rawLeaf100 ? 1 : depth;
  bool get dragCancel => this == horizontalCancel || this == verticalCancel || this == panCancel;
  bool get twoFingers => this == pinch || this == rotation || this == twoPan;

  /// 用相同数量的盒子、监听器及同一 view 尺寸挂载两侧。
  Widget target(EventCalls calls, {required bool div, required bool listener}) {
    Widget? child;
    for (var level = 0; level < depth; level++) {
      if (level < listeners) {
        child = div
            ? Div(
                event: calls.div(this, listener: listener, leaf: child == null),
                child: child,
              )
            : calls.flutter(this, child, listener: listener);
      } else {
        child = div ? Div(child: child) : native.SizedBox(child: child);
      }
    }
    if (this == tapExit) {
      child = native.Align(
        alignment: Alignment.topLeft,
        child: native.SizedBox(width: 120, height: 120, child: child),
      );
    }
    if (div) child = EventEngin.root(child: child!);
    return Directionality(key: UniqueKey(), textDirection: .ltr, child: child!);
  }

  /// 真实 binding 和测试 binding 共用几何校验，不把空盒算成监听者。
  void verifyPath(Iterable<HitTestEntry> hits, bool div) {
    // 嵌套手势还会插入语义节点，只核对实际参与的盒子。
    if (this == tap10) {
      hits = hits.where((hit) => div ? hit.target is RenderDiv : hit.target is RenderPointerListener);
    }
    var level = 0;
    for (final hit in hits.take(depth)) {
      final target = hit.target;
      final active = level < listeners;
      final correct = div
          ? target is RenderDiv && (EventEngin.of(target)?.event != null) == active
          : (active ? target is RenderPointerListener : target is RenderConstrainedBox);
      if (!correct) throw StateError('$name div=$div level=$level target=$target');
      level++;
    }
    if (level != depth) throw StateError('$name div=$div depth=$level expected=$depth');
  }
}
