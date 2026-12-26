import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart';

/// 为测量 Div 和溢出命中提供不参与样式级联、手势和布局计数的约束。
class TestBox extends SingleChildRenderObjectWidget {
  const TestBox({super.key, this.width, this.height, this.constraints, super.child});
  final double? width, height;
  final BoxConstraints? constraints;

  BoxConstraints get _limits => constraints ?? BoxConstraints.tightFor(width: width, height: height);

  @override
  RenderConstrainedBox createRenderObject(BuildContext context) => RenderConstrainedBox(additionalConstraints: _limits);

  @override
  void updateRenderObject(BuildContext context, RenderConstrainedBox renderObject) {
    renderObject.additionalConstraints = _limits;
  }
}

/// 对照组直接使用布局协议，不在被测视图外再引入一层 Div。
class TestFrame extends SingleChildRenderObjectWidget {
  const TestFrame({super.key, this.alignment = Alignment.center, this.widthFactor, this.heightFactor, super.child});
  final AlignmentGeometry alignment;
  final double? widthFactor, heightFactor;

  @override
  RenderPositionedBox createRenderObject(BuildContext context) => RenderPositionedBox(
    alignment: alignment,
    widthFactor: widthFactor,
    heightFactor: heightFactor,
    textDirection: Directionality.maybeOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderPositionedBox renderObject) {
    renderObject
      ..alignment = alignment
      ..widthFactor = widthFactor
      ..heightFactor = heightFactor
      ..textDirection = Directionality.maybeOf(context);
  }
}

class TestInsets extends SingleChildRenderObjectWidget {
  const TestInsets({super.key, required this.padding, super.child});
  final EdgeInsetsGeometry padding;

  @override
  RenderPadding createRenderObject(BuildContext context) =>
      RenderPadding(padding: padding, textDirection: Directionality.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderPadding renderObject) {
    renderObject
      ..padding = padding
      ..textDirection = Directionality.maybeOf(context);
  }
}

/// 没有 SliverList 虚拟索引能力的对照组。只把当前挂载的子项交给文档。
class MountedSliver extends SliverMultiBoxAdaptorWidget {
  MountedSliver({
    super.key,
    required IndexedWidgetBuilder itemBuilder,
    required int itemCount,
    this.gridDelegate,
    ChildIndexGetter? findChildIndexCallback,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
  }) : super(
         delegate: SliverChildBuilderDelegate(
           itemBuilder,
           childCount: itemCount,
           findChildIndexCallback: findChildIndexCallback,
           addAutomaticKeepAlives: addAutomaticKeepAlives,
           addRepaintBoundaries: addRepaintBoundaries,
           addSemanticIndexes: addSemanticIndexes,
         ),
       );

  final SliverGridDelegate? gridDelegate;

  @override
  RenderSliverMultiBoxAdaptor createRenderObject(BuildContext context) {
    final manager = context as SliverMultiBoxAdaptorElement;
    return gridDelegate == null
        ? RenderSliverList(childManager: manager)
        : RenderSliverGrid(childManager: manager, gridDelegate: gridDelegate!);
  }

  @override
  void updateRenderObject(BuildContext context, RenderSliverMultiBoxAdaptor renderObject) {
    if (renderObject is RenderSliverGrid) renderObject.gridDelegate = gridDelegate!;
  }
}

/// 只参与排版的独立段落，不注册文档成员或文字解析器。
class PlainParagraph extends LeafRenderObjectWidget {
  const PlainParagraph(this.span, {super.key});
  final InlineSpan span;
  @override
  RenderParagraph createRenderObject(BuildContext context) => RenderParagraph(span, textDirection: .ltr);

  @override
  void updateRenderObject(BuildContext context, RenderParagraph renderObject) {
    renderObject.text = span;
  }
}
