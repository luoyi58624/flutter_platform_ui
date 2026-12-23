
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import '../../../official_widgets.dart';

import '../internal/sliver/builder.dart';
import '../internal/sliver/eager.dart';
import '../internal/sliver/extent_index.dart';
import '../internal/sliver/layout.dart';
import '../internal/sliver/recycler.dart';
import '../internal/sliver/render.dart' show ElSliverRecyclerController, RenderNaturalSliver;

export '../internal/sliver/render.dart' show ElSliverRecyclerController;

/// 自然尺寸列表，支持全量常驻、按需构建、复用以及按需分隔符。
abstract class ElSliverList extends Widget {
  /// 全量挂载和测量子项，滚动时只绘制可见内容。
  const factory ElSliverList({
    Key? key,
    required List<Widget> children,
    double spacing,
    bool center,
    bool stretch,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _EagerList;

  /// 按缓存窗口构建，离开窗口后销毁未请求 KeepAlive 的子树。
  factory ElSliverList.builder({
    Key? key,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    double spacing,
    bool center,
    bool stretch,
    ChildIndexGetter? findChildIndexCallback,
    bool addAutomaticKeepAlives,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _BuilderList;

  /// 按类型复用子树，构建器通过活索引监听条目换绑。
  const factory ElSliverList.recycler({
    Key? key,
    required int itemCount,
    required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
    double spacing,
    bool center,
    bool stretch,
    Object? Function(int)? itemType,
    int maxRecycledItems,
    ElSliverRecyclerController? controller,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _RecyclerList;

  /// 按需构建条目与分隔符，间距由分隔符尺寸决定，末项后不添加分隔符。
  factory ElSliverList.separated({
    Key? key,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    required IndexedWidgetBuilder separatorBuilder,
    ChildIndexGetter? findItemIndexCallback,
    bool addAutomaticKeepAlives,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _SeparatedList;

  /// 是否为每个条目隔离重绘，默认 true。
  bool get addRepaintBoundaries;

  /// 是否为条目提供业务语义索引，默认 true。
  bool get addSemanticIndexes;

  /// 默认构造的常驻子项，按需构造为空列表。
  List<Widget> get children;

  /// 当前条目数量，不包含 separated 的分隔符。
  int get itemCount;

  /// 复用模式的结构类型分组。
  Object? Function(int)? get itemType;

  /// 相邻条目的主轴间距，分隔符构造为零。
  double get spacing;

  /// 是否沿交叉轴居中；子项只受交叉轴最大尺寸约束，可以比内容区更窄。
  bool get center;

  /// 是否撑满交叉轴；开启后交叉轴没有余量，[center] 不再产生效果。
  bool get stretch;
}

class _EagerList extends EagerSliver implements ElSliverList {
  const _EagerList({
    super.key,
    required super.children,
    this.spacing = 0,
    this.center = false,
    this.stretch = false,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  @override
  final double spacing;
  @override
  final bool center;
  @override
  final bool stretch;

  @override
  Object? Function(int)? get itemType => null;

  @override
  SliverLayoutSpec get spec => _ListSpec(spacing, center, stretch);
}

class _BuilderList extends BuilderSliver implements ElSliverList {
  _BuilderList({
    super.key,
    required this.itemCount,
    required IndexedWidgetBuilder itemBuilder,
    this.spacing = 0,
    this.center = false,
    this.stretch = true,
    ChildIndexGetter? findChildIndexCallback,
    bool addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
  }) : assert(itemCount >= 0),
        super(
        childCount: itemCount,
        delegate: SliverChildBuilderDelegate(
          itemBuilder,
          childCount: itemCount,
          findChildIndexCallback: findChildIndexCallback,
          addAutomaticKeepAlives: addAutomaticKeepAlives,
          addRepaintBoundaries: addRepaintBoundaries,
          addSemanticIndexes: addSemanticIndexes,
        ),
      );

  @override
  final int itemCount;
  @override
  final double spacing;
  @override
  final bool center;
  @override
  final bool stretch;
  @override
  final bool addRepaintBoundaries;
  @override
  final bool addSemanticIndexes;

  @override
  List<Widget> get children => const [];

  @override
  SliverLayoutSpec get spec => _ListSpec(spacing, center, stretch);
}

class _SeparatedList extends BuilderSliver implements ElSliverList {
  _SeparatedList({
    super.key,
    required this.itemCount,
    required IndexedWidgetBuilder itemBuilder,
    required IndexedWidgetBuilder separatorBuilder,
    ChildIndexGetter? findItemIndexCallback,
    bool addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
  }) : assert(itemCount >= 0),
        super(
        childCount: math.max(0, itemCount * 2 - 1),
        // 条目与分隔符分开估算尺寸。
        itemType: _isItem,
        delegate: SliverChildBuilderDelegate(
              (context, index) => index.isEven ? itemBuilder(context, index ~/ 2) : separatorBuilder(context, index ~/ 2),
          childCount: math.max(0, itemCount * 2 - 1),
          findChildIndexCallback: findItemIndexCallback == null
              ? null
              : (key) {
            final index = findItemIndexCallback(key);
            return index == null ? null : index * 2;
          },
          addAutomaticKeepAlives: addAutomaticKeepAlives,
          addRepaintBoundaries: addRepaintBoundaries,
          addSemanticIndexes: addSemanticIndexes,
          semanticIndexCallback: (_, index) => index.isEven ? index ~/ 2 : null,
        ),
      );

  static Object? _isItem(int index) => index.isEven;

  @override
  final int itemCount;
  @override
  final bool addRepaintBoundaries;
  @override
  final bool addSemanticIndexes;

  @override
  List<Widget> get children => const [];
  @override
  double get spacing => 0;
  @override
  bool get center => false;
  @override
  bool get stretch => true;

  @override
  SliverLayoutSpec get spec => const _ListSpec(0, false, true);
}

class _RecyclerList extends RecyclerSliver implements ElSliverList {
  const _RecyclerList({
    super.key,
    required super.itemCount,
    required super.itemBuilder,
    this.spacing = 0,
    this.center = false,
    this.stretch = true,
    super.itemType,
    super.maxRecycledItems,
    this.controller,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  @override
  final double spacing;
  @override
  final bool center;
  @override
  final bool stretch;
  final ElSliverRecyclerController? controller;

  @override
  List<Widget> get children => const [];

  @override
  RenderNaturalSliver createRenderObject(BuildContext context) =>
      super.createRenderObject(context)..controller = controller;

  @override
  void updateRenderObject(BuildContext context, RenderNaturalSliver renderObject) {
    renderObject.controller = controller;
    super.updateRenderObject(context, renderObject);
  }

  @override
  SliverLayoutSpec get spec => _ListSpec(spacing, center, stretch);
}


class _ListSpec extends SliverLayoutSpec {
  const _ListSpec(this.spacing, this.center, this.stretch) : assert(spacing >= 0 && spacing < double.infinity);

  final double spacing;
  final bool center;
  final bool stretch;

  @override
  SliverLayout createLayout() => _ListLayout(this);

  @override
  bool operator ==(Object other) =>
      other is _ListSpec && spacing == other.spacing && center == other.center && stretch == other.stretch;

  @override
  int get hashCode => Object.hash(spacing, center, stretch);
}

// 一维排列：位置即尺寸前缀和加间距，条目后的间距归它所有。
class _ListLayout extends SliverLayout {
  _ListLayout(this.spec);

  final _ListSpec spec;
  late ExtentIndex _extents;

  @override
  bool get orderedPositions => true;

  @override
  void rebuild(int count, List<Object?> types, SliverConstraints constraints) =>
      _extents = ExtentIndex(extentGroups(count, types));

  // 只约束交叉轴，主轴尺寸交给条目自身。
  @override
  BoxConstraints childConstraints(SliverConstraints constraints) {
    final cross = constraints.crossAxisExtent;
    final min = spec.stretch ? cross : 0.0;
    return constraints.axis == Axis.vertical
        ? BoxConstraints(minWidth: min, maxWidth: cross)
        : BoxConstraints(minHeight: min, maxHeight: cross);
  }

  @override
  double get total => _extents.total + math.max(0, count - 1) * spec.spacing;

  @override
  double startOf(int index) => _extents.prefix(index) + index * spec.spacing;

  @override
  double crossOf(int index, Size childSize, SliverConstraints constraints) {
    final extent = constraints.axis == Axis.vertical ? childSize.width : childSize.height;
    final remaining = math.max(0.0, constraints.crossAxisExtent - extent);
    if (spec.center) return remaining / 2;
    return axisDirectionIsReversed(constraints.crossAxisDirection) ? remaining : 0;
  }

  @override
  List<int> indicesIn(double start, double end) {
    if (count == 0) return const [];
    final first = start <= 0 ? 0 : _extents.indexAt(start, spacing: spec.spacing, preferFirst: true);
    final last = math.max(first, _extents.indexAt(end - precisionErrorTolerance, spacing: spec.spacing));
    return List<int>.generate(last - first + 1, (offset) => first + offset, growable: false);
  }

  @override
  bool measure(int index, double extent) => _extents.measure(index, extent);

  // 远跳到未测区域时按估值取首个条目作锚点，补测缓存区上方的条目不会推走视口内容。
  @override
  int? anchorAt(double pixels) => _extents.indexAt(pixels, spacing: spec.spacing);
}
