import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import '../../../official_widgets.dart';

import '../nested/chain.dart' show ElNestedScrollParent;
import '../nested/delta_source.dart' show ElScrollDeltaSource;
import '../position.dart' show ElScrollHostPosition;
import 'refresher.dart';

part 'controller.dart';
part 'internal.dart';

/// 两种视口共用的刷新指示器，只在启用下拉刷新时挂载。
final class ScrollRefresh extends RenderObjectWidget {
  const ScrollRefresh({super.key, required this.onRefresh, required this.refresherBuilder, this.controller});

  /// 松手达到阈值或主动刷新时执行的任务。
  final Future<void> Function() onRefresh;

  /// 在视口内解析刷新策略，嵌套时 Scrollable.of(context) 指向当前列表。
  final ElRefresher Function(BuildContext context) refresherBuilder;

  /// 仅在当前刷新器挂载期间绑定。
  final ElRefreshController? controller;

  @override
  RenderObjectElement createElement() => _RefreshElement(this);

  @override
  RenderBoxRefresh createRenderObject(BuildContext context) {
    final position = Scrollable.of(context).position as ElScrollHostPosition;
    return RenderBoxRefresh._(_RefreshMotion(position, refresherBuilder(context), onRefresh), controller);
  }

  @override
  void updateRenderObject(BuildContext context, RenderBoxRefresh renderObject) {
    renderObject
      ..position = Scrollable.of(context).position as ElScrollHostPosition
      ..controller = controller
      ..refresher = refresherBuilder(context)
      .._motion.onRefresh = onRefresh;
  }
}

/// 仅在 Sliver 视口中把刷新间隙转换成滚动几何。
final class SliverRefresh extends SingleChildRenderObjectWidget {
  const SliverRefresh({super.key, required ScrollRefresh super.child});

  @override
  RenderSliver createRenderObject(BuildContext context) => _RenderSliverRefresh();
}
