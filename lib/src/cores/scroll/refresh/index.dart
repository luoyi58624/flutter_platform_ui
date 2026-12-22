import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

import '../nested/chain.dart' show ElNestedScrollParent;
import '../nested/delta_source.dart' show ElScrollDeltaSource;
import '../position.dart' show ElScrollHostPosition;
import 'refresher.dart';

part 'controller.dart';
part 'internal.dart';

/// 列表直接插入的刷新 Sliver，只在启用下拉刷新时挂载。
final class SliverRefresh extends RenderObjectWidget {
  const SliverRefresh({super.key, required this.onRefresh, required this.refresherBuilder, this.controller});

  /// 松手达到阈值或主动刷新时执行的任务。
  final Future<void> Function() onRefresh;

  /// 在视口内解析刷新策略，嵌套时 Scrollable.of(context) 指向当前列表。
  final ElRefresher Function(BuildContext context) refresherBuilder;

  /// 仅在当前刷新器挂载期间绑定。
  final ElRefreshController? controller;

  @override
  RenderObjectElement createElement() => _RefreshElement(this);

  @override
  RenderSliver createRenderObject(BuildContext context) {
    final position = Scrollable.of(context).position as ElScrollHostPosition;
    return _RenderSliverRefresh(_RefreshMotion(position, refresherBuilder(context), onRefresh), controller);
  }

  @override
  void updateRenderObject(BuildContext context, covariant RenderSliver renderObject) {
    (renderObject as _RenderSliverRefresh)
      ..position = Scrollable.of(context).position as ElScrollHostPosition
      ..controller = controller
      ..refresher = refresherBuilder(context)
      .._motion.onRefresh = onRefresh;
  }
}
