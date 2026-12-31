import 'package:flutter/foundation.dart' show VoidCallback, internal;
import 'package:flutter/scheduler.dart';

import '../../../../../../flutter_widgets.dart' show Element;

/// 样式读者的构建期判定：记录构建来源，决定读者能否在本帧重建。
abstract final class BuildDependencyPhase {
  static Element? _origin;

  /// 在 Flutter 更新视图渲染对象期间，记录已知处于构建分支中的 Element。
  @internal
  static void withOrigin(Element origin, VoidCallback update) {
    final previous = _origin;
    _origin = origin;
    try {
      update();
    } finally {
      _origin = previous;
    }
  }

  /// 当前帧能否安全地将样式读者加入构建队列。
  @internal
  static bool canMarkDependent(Element reader) {
    if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.persistentCallbacks) return true;
    final origin = _origin;
    // 物理后代可交给各自构建域在本帧调度，LayoutBuilder 会在布局阶段重建；跨 Overlay 读者仍需延期。
    if (origin == null || reader.depth <= origin.depth) return false;
    var isDescendant = false;
    reader.visitAncestorElements((ancestor) {
      isDescendant = identical(ancestor, origin);
      return ancestor.depth > origin.depth;
    });
    return isDescendant;
  }

  /// 在当前帧结束后派发，并保证读者能在下一帧重建。
  @internal
  static void scheduleFlush(FrameCallback flush) {
    final binding = SchedulerBinding.instance;
    binding.addPostFrameCallback(flush);
    binding.scheduleFrame();
  }
}
