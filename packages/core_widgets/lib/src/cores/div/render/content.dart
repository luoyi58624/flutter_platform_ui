import 'package:flutter/rendering.dart';

import '../../../../flutter_widgets.dart' show Widget;
import '../../../styles/style/resolved.dart';
import '../icon/engine.dart';
import '../semantics/semantics.dart';
import '../style/engin/bit_mask.dart';
import '../text/engine.dart';
import 'render.dart';

/// 按需创建的自绘内容。仅描述布局、绘制和载荷，不接收声明或管理 Element。
abstract interface class DivContent {
  /// 手工盒子不创建 Element，拒绝需要额外插槽或语义子树的输入。
  static void validateManual(Object? payload, Semantics? semantics) {
    if (payload is Widget ||
        payload is RenderObject ||
        (payload is VectorIconData && (payload.placeholder != null || payload.error != null))) {
      throw FlutterError('RenderDiv.resolved 的 child 只接受自绘载荷，不能传入 Widget 或 RenderObject。');
    }
    if (semantics != null &&
        (declaresSiblingBlocking(semantics) ||
            (semantics.container && (payload is Iterable || payload is InlineSpan)))) {
      throw FlutterError('该语义结构需要 Element 拆分子树，请改用 Div。');
    }
  }

  /// 创建实际载荷需要的内容模块，普通 Widget 子树由 Element 管理。
  static DivContent? create(RenderDiv host, Object? payload) => switch (payload) {
    null => null,
    VectorIconData icon => IconEngine(host, icon),
    _ => TextEngine(host, payload),
  };

  /// 字体图标仍为文本字形，只有显式矢量载荷切换内容模块。普通字符串始终是文本。
  static bool canUpdate(DivContent current, Object? payload) => (current is IconEngine) == (payload is VectorIconData);

  /// 行内文字的选区沿用父段落行高，需要覆盖自身字框内的边框装饰。
  static bool hasInlineTextSelection(RenderDiv host) {
    if (host.parentData is! DivTextParentData) return false;
    final content = host.content;
    return content is TextEngine && content.selectionParticipant?.currentSelectionRange != null;
  }

  /// 当前内容载荷。
  Object? get payload;

  /// 更新载荷并失效需要重算的内容。
  void setPayload(Object? value);

  /// 仅在子树结构不变时直接消费新载荷。
  bool tryUpdatePayload(Object? value);

  /// 安装内容专用的子项数据。
  void setupParentData(RenderObject child);

  /// 在盒内约束下排布或试算内容。
  Size layout(
    BoxConstraints constraints,
    Offset origin, {
    required ResolvedStyle style,
    bool fillWidth = false,
    bool dry = false,
  });

  /// 最终内容区确定后更新对齐及附属几何。
  void finishLayout(Size contentSize);

  /// 查询内容的固有宽度。
  double intrinsicWidth({required bool isMin});

  /// 查询内容的固有高度。
  double intrinsicHeight(double width, {required bool isMin});

  /// 查询当前真实内容的基线。
  double? actualBaseline(TextBaseline baseline);

  /// 在试算约束及最终内容区中查询基线。
  double? dryBaseline(
    BoxConstraints constraints,
    Size contentSize,
    Offset origin,
    TextBaseline baseline, {
    bool fillWidth = false,
  });

  /// 绘制内容及其附属层。
  void paint(PaintingContext context, Offset offset);

  /// 不含盒装饰时，能否将透明度直接合入内容的前景色。
  bool canPaintOpacity(ResolvedStyle style);

  /// 开始一轮宿主命中，清除上轮临时结果。
  void beginHitTest();

  /// 按内容自身几何执行命中。
  bool hitTest(BoxHitTestResult result, Offset position);

  /// 当前内容贡献的鼠标光标。
  MouseCursor get cursor;

  /// 内容是否需要合成层。
  bool get needsCompositing;

  /// 自绘内容是否因排版溢出而被裁切。
  bool get isClipped;

  /// 将内容子项的局部坐标接入宿主变换。
  void applyPaintTransform(RenderBox child, Matrix4 transform);

  /// 贡献内容自身的无障碍配置。
  void describeSemantics(SemanticsConfiguration config);

  /// 已提交样式变化后更新内容缓存。
  void styleCommit(ResolvedStyle previous, ResolvedStyle current, FieldMask changedMask);

  /// 真实渲染宿主加入树后重建内容协作关系。
  void attach();

  /// 真实渲染宿主离树后解除内容协作关系。
  void detach();

  /// 释放内容模块及其所有资源。
  void dispose();
}
