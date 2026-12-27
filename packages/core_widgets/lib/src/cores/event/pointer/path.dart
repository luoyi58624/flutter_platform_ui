import 'package:flutter/gestures.dart';

import '../engin.dart' show EventInput;

/// 未接管整个 view 的组件树也只投递一次真实命中表；不注册路由或手势识别器。
/// 独立输入域直接从 binding 取几何，因而不会再调用这个命中目标。
final class InputPath._(final Iterable<HitTestEntry> path) implements HitTestTarget {
  static final _paths = Expando<InputPath>();

  /// BoxHitTestResult.wrap 共享 path 而不共享 result，按 path 去重。
  static void record(HitTestResult result) {
    if (EventInput.collecting) return;
    final path = result.path;
    if (_paths[path] != null) return;
    final batch = _paths[path] = InputPath._(path);
    result.add(HitTestEntry(batch));
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (EventInput.dispatch(event, path) && event is PointerSignalEvent) {
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (input) => input.respond(allowPlatformDefault: false),
      );
    }
  }
}
