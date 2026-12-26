import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style;
import '../../div/index.dart' show Div;
import '../../div/render/div.dart' show RenderDiv;
import '../../scroll/viewport.dart' show ScrollViewport;
import '../../selection/core/core.dart' show SelectionParticipant, SelectionParticipantHost;
import '../../selection/core/selection_path.dart' show roundedSelectionPath;
import '../document/edit_buffer.dart' show EditBuffer;
import '../selection/participant.dart';
import 'line.dart';

enum _EditableSlot { viewport, placeholder, caretMotion }

/// 在 Scrollable 内、平台滚动条占位之后测量正文视口、占位文字和光标叠层。
class EditableLayout extends MultiChildRenderObjectWidget {
  EditableLayout({
    super.key,
    required this.scope,
    required this.minLine,
    required this.maxLine,
    required this.singleLine,
    required this.paddingHost,
    required this.paddingResolver,
    required this.horizontalScroll,
    required this.onLayout,
    required this.onLinesChanged,
    required this.documentMember,
    required this.documentAtomic,
    required Widget viewport,
    required Widget caretMotion,
    Widget? placeholder,
  }) : super(
         children: [
           _EditableLayoutChild(
             key: const ValueKey(_EditableSlot.viewport),
             slot: _EditableSlot.viewport,
             child: viewport,
           ),
           if (placeholder != null)
             _EditableLayoutChild(
               key: const ValueKey(_EditableSlot.placeholder),
               slot: _EditableSlot.placeholder,
               child: placeholder,
             ),
           _EditableLayoutChild(
             key: const ValueKey(_EditableSlot.caretMotion),
             slot: _EditableSlot.caretMotion,
             child: Div(
               style: Style(pointerEvents: .none),
               child: caretMotion,
             ),
           ),
         ],
       );

  final EditableScope scope;

  /// 自然高度的视觉行数范围。
  final int minLine;
  final int? maxLine;

  /// 是否单行：父级给出紧高度时行盒撑满正文视口，文字垂直居中。
  final bool singleLine;
  final RenderDiv? paddingHost;
  final EdgeInsets Function(EdgeInsets) paddingResolver;

  /// 双轴正文的横向滚动通知，横向滚动端口在布局节点外侧。
  final Listenable? horizontalScroll;
  final VoidCallback onLayout;

  /// 行挂载、卸载、重新排版或随滚动移动后调用，光标叠层据此重绘。
  final VoidCallback onLinesChanged;

  /// 正文是否作为成员参与所在文档；可编辑的密码框或禁用交互时不参与。
  final bool documentMember;

  /// 参与文档选区时，是否将正文整体视为一个原子位置。
  final bool documentAtomic;

  @override
  RenderEditableLayout createRenderObject(BuildContext context) => RenderEditableLayout(
    scope,
    minLine,
    maxLine,
    singleLine,
    paddingHost,
    paddingResolver,
    horizontalScroll,
    onLayout,
    onLinesChanged,
    documentMember,
    documentAtomic,
  );

  @override
  void updateRenderObject(BuildContext context, RenderEditableLayout renderObject) => renderObject.update(
    scope,
    minLine,
    maxLine,
    singleLine,
    paddingHost,
    paddingResolver,
    horizontalScroll,
    onLayout,
    onLinesChanged,
    documentMember,
    documentAtomic,
  );
}

class _EditableLayoutParentData extends ContainerBoxParentData<RenderBox> {
  _EditableSlot? slot;
}

class _EditableLayoutChild extends ParentDataWidget<_EditableLayoutParentData> {
  const _EditableLayoutChild({super.key, required this.slot, required super.child});

  final _EditableSlot slot;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _EditableLayoutParentData;
    if (data.slot == slot) return;
    data.slot = slot;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => EditableLayout;
}

/// 测量正文视口与占位文字，在正文下方绘制连续色带，正文整体参与文档选区。
class RenderEditableLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EditableLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EditableLayoutParentData>
    implements SelectionParticipantHost {
  RenderEditableLayout(
    this._scope,
    this._minLine,
    this._maxLine,
    this._singleLine,
    this._paddingHost,
    this._paddingResolver,
    this._horizontalScroll,
    this._onLayout,
    this._onLinesChanged,
    this._documentMember,
    this._documentAtomic,
  ) : _layoutRevision = _scope.layoutRevision,
      _docRevision = _scope.buffer.docRevision;

  // 沿渲染父链登记到所在的最外层文档；浮层里的正文不会并入锚点所在的页面。
  late final EditableDocumentParticipant _document = EditableDocumentParticipant(
    box: this,
    scopeOf: () => _scope,
    viewportOf: () => viewportRect,
    atomicOf: () => _documentAtomic,
    participatesOf: () => _documentMember,
  );

  @override
  SelectionParticipant get selectionParticipant => _document;

  /// 换文档的过渡帧中，选区后端不能复用旧缓冲区的排版几何。
  bool usesBuffer(EditBuffer buffer) => identical(_scope.buffer, buffer);

  /// 文档选区在全文中的范围，没有选中文字时为 null。
  TextRange? get documentRange => _document.documentRange;

  /// 文档高亮是否覆盖本地坐标中的点。
  bool documentSelectionContains(Offset local) => _document.documentSelectionContains(local);

  bool _documentMember;
  bool _documentAtomic;
  int _docRevision;
  final Set<ScrollViewport> _viewports = {};

  EditableScope _scope;
  int _minLine;
  int? _maxLine;
  bool _singleLine;
  RenderDiv? _paddingHost;
  EdgeInsets Function(EdgeInsets) _paddingResolver;
  Listenable? _horizontalScroll;
  int _layoutRevision;
  VoidCallback _onLayout;
  VoidCallback _onLinesChanged;
  final _heightProbe = EditableLineLayout();

  // 写回行距期间共享状态的通知来自本节点自己，不必再标记重排。
  bool _applyingLineMetrics = false;

  /// 真正接收滚动偏移的正文视口。
  Rect viewportRect = Rect.zero;

  // 最近一次布局是否按内容测量高度；是则文字变化需要重新布局。
  bool _autoHeight = false;
  Rect _placeholderRect = Rect.zero;

  void update(
    EditableScope scope,
    int minLine,
    int? maxLine,
    bool singleLine,
    RenderDiv? paddingHost,
    EdgeInsets Function(EdgeInsets) paddingResolver,
    Listenable? horizontalScroll,
    VoidCallback onLayout,
    VoidCallback onLinesChanged,
    bool documentMember,
    bool documentAtomic,
  ) {
    final scopeChanged = !identical(scope, _scope);
    if (scopeChanged) {
      if (attached) _unbindScope();
      _scope.documentSelection = null;
      _scope = scope;
      _docRevision = scope.buffer.docRevision;
      _documentContentChanged();
      if (attached) _bindScope();
    }
    final changed =
        scopeChanged ||
        scope.layoutRevision != _layoutRevision ||
        minLine != _minLine ||
        maxLine != _maxLine ||
        singleLine != _singleLine;
    final modeChanged = documentAtomic != _documentAtomic;
    final memberChanged = documentMember != _documentMember;
    _minLine = minLine;
    _maxLine = maxLine;
    _singleLine = singleLine;
    _paddingResolver = paddingResolver;
    _setPaddingHost(paddingHost);
    if (!identical(horizontalScroll, _horizontalScroll)) {
      if (attached) _horizontalScroll?.removeListener(_repaintSelection);
      _horizontalScroll = horizontalScroll;
      if (attached) _horizontalScroll?.addListener(_repaintSelection);
      _repaintSelection();
    }
    _documentMember = documentMember;
    _documentAtomic = documentAtomic;
    if (modeChanged) {
      // 字符偏移与框前、框后两个位置无法互换，切换读写模式时撤下正文持有的端点。
      _document.notifySelectionContentChanged(replaced: true);
    }
    if (modeChanged || memberChanged) {
      _document.reattachSelectionRoot();
      _document.syncDocumentSelection();
    }
    _layoutRevision = scope.layoutRevision;
    _onLayout = onLayout;
    _onLinesChanged = onLinesChanged;
    if (changed || paddingHost != null) markNeedsLayout();
  }

  // 光标由独立的叠层绘制；色带的范围、可见性或颜色变了才重绘本节点。
  void _handleScopeChanged() {
    if (_applyingLineMetrics) {
      _layoutRevision = _scope.layoutRevision;
      return;
    }
    if (_bandState != _paintedBand) markNeedsPaint();
    if (_layoutRevision == _scope.layoutRevision) return;
    _layoutRevision = _scope.layoutRevision;
    markNeedsLayout();
  }

  void _repaintSelection() {
    if (_paintedBand != null) markNeedsPaint();
  }

  // 行在视口内的位置变了，色带与文档几何跟着刷新。
  void _handleLinesChanged() {
    _repaintSelection();
    _onLinesChanged();
    _document.notifySelectionGeometryChanged();
  }

  void _handleBufferChanged() {
    if (_bandState != _paintedBand) markNeedsPaint();
    final revision = _scope.buffer.docRevision;
    if (revision == _docRevision) return;
    _docRevision = revision;
    // 有界固定高度下，文字变化的重排交给受影响的正文行。
    if (_autoHeight) markNeedsLayout();
    _documentContentChanged();
  }

  // 输入框整体参与，换值后重新投影到全文；按字符参与的正文偏移在替换后失效。
  void _documentContentChanged() {
    _document.notifySelectionContentChanged(replaced: !_documentAtomic);
    _document.syncDocumentSelection();
  }

  void _bindScope() {
    _scope
      ..addListener(_handleScopeChanged)
      ..onLinesChanged = _handleLinesChanged;
    _scope.buffer.addListener(_handleBufferChanged);
  }

  void _unbindScope() {
    _scope.removeListener(_handleScopeChanged);
    if (_scope.onLinesChanged == _handleLinesChanged) _scope.onLinesChanged = null;
    _scope.buffer.removeListener(_handleBufferChanged);
  }

  // 行与本节点之间的滚动视口；滚动不会重新布局本节点，需要单独跟随。
  void _syncViewports() {
    final next = <ScrollViewport>{};
    for (final line in _scope.lines.values) {
      if (!line.attached) continue;
      for (RenderObject? node = line.parent; node != null && !identical(node, this); node = node.parent) {
        if (node is ScrollViewport) next.add(node);
      }
      break;
    }
    if (next.length == _viewports.length && next.every(_viewports.contains)) return;
    _clearViewports();
    for (final viewport in next) {
      viewport.scrollOffsetListenable.addListener(_handleLinesChanged);
    }
    _viewports.addAll(next);
  }

  void _clearViewports() {
    for (final viewport in _viewports) {
      viewport.scrollOffsetListenable.removeListener(_handleLinesChanged);
    }
    _viewports.clear();
  }

  void _setPaddingHost(RenderDiv? host) {
    if (identical(host, _paddingHost)) return;
    if (attached) _paddingHost?.releasePadding(this);
    _paddingHost = host;
    if (attached) host?.delegatePadding(this);
    markNeedsLayout();
  }

  EdgeInsets get _padding => _paddingResolver(_paddingHost?.resolvedPadding ?? EdgeInsets.zero);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _paddingHost?.delegatePadding(this);
    _horizontalScroll?.addListener(_repaintSelection);
    _bindScope();
    // 同帧重挂时色带保留原范围；范围真正变化时由文档下发。
    _document.reattachSelectionRoot();
  }

  @override
  void detach() {
    _paddingHost?.releasePadding(this);
    // 预测返回会在同帧移动整个文档，参与者保留原范围直到确认编辑器没有重挂。
    _document.detachFromSelectionRoot();
    _clearViewports();
    _unbindScope();
    _horizontalScroll?.removeListener(_repaintSelection);
    super.detach();
  }

  @override
  void dispose() {
    _document.dispose();
    _heightProbe.dispose();
    super.dispose();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EditableLayoutParentData) child.parentData = _EditableLayoutParentData();
  }

  double _textHeight(double viewportWidth, double availableHeight, EdgeInsets padding) {
    // 自然高度按基准行距测量，与外部定高时写回的实际行距无关。
    final rowHeight = _scope.baseLineHeight;
    final minHeight = _minLine * rowHeight;
    final maxHeight = math.min((_maxLine?.toDouble() ?? double.infinity) * rowHeight, availableHeight);
    if (maxHeight <= minHeight || _scope.buffer.lineCount * rowHeight >= maxHeight) {
      return math.max(minHeight, maxHeight);
    }
    final config = _scope.config;
    final width = math.max(0.0, viewportWidth - padding.horizontal - config.caretWidth);
    var height = 0.0;
    // 只测到可见高度的上限；不能复用挂载行在上一轮宽度下的 layoutOf 缓存。
    for (var line = 0; line < _scope.buffer.lineCount && height < maxHeight; line++) {
      _heightProbe.perform(
        _scope,
        line,
        minWidth: width,
        maxWidth: config.softWrap ? width : double.infinity,
        strut: _scope.baseStrut,
      );
      height += _heightProbe.height;
    }
    return math.max(minHeight, math.min(maxHeight, height));
  }

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    if (!constraints.hasBoundedWidth) {
      throw FlutterError('编辑器需要有界宽度，才能确定正文换行。');
    }

    final width = constraints.maxWidth;
    final bodyWidth = width;
    final padding = _padding;
    final bodyMaxHeight = constraints.maxHeight;
    // 父级给出紧高度时直接使用；其余情况按内容和行数范围测量自然高度。
    // 父级高度无界且不限行数时测量全部内容。
    final external = constraints.hasBoundedHeight && constraints.hasTightHeight;
    final autoHeight = !external;
    if (!dry) _autoHeight = autoHeight;
    final RenderBox? measuredViewport;
    final double preferredBodyHeight;
    if (!dry && autoHeight && _scope.config.softWrap && _scope.config.inlineRules.isNotEmpty) {
      // 行内组件的宽度来自真实子项。先测收缩视口，让换行和自然高度在同一轮布局完成。
      measuredViewport = firstChild!;
      final pitch = _scope.baseLineHeight;
      final parentMin = constraints.minHeight;
      final maxLines = _maxLine;
      final maxHeight = maxLines == null
          ? bodyMaxHeight
          : math.max(parentMin, math.min(bodyMaxHeight, maxLines * pitch + padding.vertical));
      final minHeight = math.min(maxHeight, math.max(parentMin, _minLine * pitch + padding.vertical));
      _syncScope(0, padding, fixed: false);
      measuredViewport.layout(
        BoxConstraints(minWidth: bodyWidth, maxWidth: bodyWidth, minHeight: minHeight, maxHeight: maxHeight),
        parentUsesSize: true,
      );
      preferredBodyHeight = measuredViewport.size.height;
    } else {
      measuredViewport = null;
      preferredBodyHeight = autoHeight
          ? _textHeight(bodyWidth, math.max(0, bodyMaxHeight - padding.vertical), padding) + padding.vertical
          : bodyMaxHeight;
    }
    final result = constraints.constrain(Size(width, preferredBodyHeight));
    if (dry) return result;

    final body = Offset.zero & result;
    viewportRect = body;
    final config = _scope.config;
    _syncScope(
      math.max(0, body.height - padding.vertical),
      padding,
      fixed: constraints.hasTightHeight,
      inlineWidth: !config.softWrap && config.inlineRules.isNotEmpty
          ? math.max(0, bodyWidth - padding.horizontal)
          : null,
    );
    _placeholderRect = Rect.fromLTWH(
      padding.left,
      padding.top,
      math.max(0.0, body.width - padding.horizontal - _scope.config.caretWidth),
      math.max(0, body.height - padding.vertical),
    );
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _EditableLayoutParentData;
      if (data.slot == _EditableSlot.placeholder) {
        // 占位文字与正文共用内容起点、可用宽度和光标留位，不参与自然高度，自身变化也不牵动正文布局。
        child.layout(
          BoxConstraints(
            minWidth: _placeholderRect.width,
            maxWidth: _placeholderRect.width,
            maxHeight: _placeholderRect.height,
          ),
        );
        data.offset = _placeholderRect.topLeft;
      } else {
        if (!identical(child, measuredViewport)) child.layout(BoxConstraints.tight(body.size));
        data.offset = body.topLeft;
      }
    }
    return result;
  }

  // 在布局子节点之前写回实际行距；没有变化时不重排各行。
  //
  // 多行一律按基准行距。单行且高度由父级决定时，行盒高度取可用高度，优先于绝对行高、行高倍数和字体度量，
  // 可用高度小于基准行距时也以它为准（字形可能被裁）。
  void _syncScope(double available, EdgeInsets padding, {required bool fixed, double? inlineWidth}) {
    final centered = _singleLine && fixed;
    final pitch = centered ? _singleRowPitch(available) : _scope.baseLineHeight;
    if (padding == _scope.contentPadding.value &&
        !_scope.needsLineMetrics(pitch, centered: centered, inlineWidth: inlineWidth)) {
      return;
    }
    _applyingLineMetrics = true;
    try {
      invokeLayoutCallback<BoxConstraints>((_) {
        _scope.contentPadding.value = padding;
        _scope.applyLineMetrics(pitch, centered: centered, inlineWidth: inlineWidth);
      });
    } finally {
      _applyingLineMetrics = false;
    }
    _layoutRevision = _scope.layoutRevision;
  }

  // 排版引擎把行盒高度四舍五入到整像素，但绘制用的基线不取整（= 行距 h 的半行距 + 字体 ascent），
  // 字形中心总在行盒顶边以下 h / 2 处。行距取可用高度 A 时字形恰好按 A 居中；A 的小数部分不足 0.5 时
  // 行盒向下取整，仍在视口之内。达到 0.5 时行盒会向上取整而溢出视口、可以滚动，此时 h 取刚好舍入到
  // floor(A) 的最大值，行盒为 floor(A)，居中偏差小于 0.25 像素。
  static double _singleRowPitch(double available) {
    if (available <= 0) return 0;
    final whole = available.floorToDouble();
    return available - whole < 0.5 ? available : whole + 0.5 - 1e-3;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layout(constraints, dry: true);

  @override
  void performLayout() {
    size = _layout(constraints, dry: false);
    _onLayout();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // 正文视口接入 Scrollable 的双区域语义。
    config.addTagForChildren(RenderViewport.useTwoPaneSemantics);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  // 编辑器自成绘制边界：光标闪烁、选区变化只重绘编辑器，不牵动外面的页面。
  @override
  bool get isRepaintBoundary => true;

  // 单行左右留白是固定的视觉安全区；滚动内容和视口尺寸保持原样，只收紧绘制范围。
  Rect get _paintClipRect {
    if (!_singleLine) return Offset.zero & size;
    final padding = _scope.contentPadding.value;
    final left = padding.left.clamp(0.0, size.width);
    final right = (size.width - padding.right).clamp(left, size.width);
    return Rect.fromLTRB(left, 0, right, size.height);
  }

  @override
  Rect describeApproximatePaintClip(RenderObject child) => _paintClipRect;

  @override
  void paint(PaintingContext context, Offset offset) {
    _syncViewports();
    context.pushClipRect(needsCompositing, offset, _paintClipRect, (context, offset) {
      _paintSelection(context.canvas, offset);
      for (var child = firstChild; child != null; child = childAfter(child)) {
        final data = child.parentData! as _EditableLayoutParentData;
        if (data.slot == _EditableSlot.placeholder) {
          final placeholder = child;
          context.pushClipRect(needsCompositing, offset, _placeholderRect, (context, offset) {
            context.paintChild(placeholder, offset + data.offset);
          });
        } else {
          context.paintChild(child, offset + data.offset);
        }
      }
    });
  }

  // 编辑和文档的选区共用同一份色带，范围及颜色不变时无需重绘。
  (TextRange, Color, bool, double)? get _bandState {
    final selection = _scope.visibleSelection;
    final config = _scope.config;
    return selection.isValid && !selection.isCollapsed
        ? (selection, config.selectionColor, config.selectionExtendToLineEnd, config.selectionRadius)
        : null;
  }

  (TextRange, Color, bool, double)? _paintedBand;

  void _paintSelection(Canvas canvas, Offset offset) {
    final band = _paintedBand = _bandState;
    if (band == null) return;
    final (selection, color, _, radius) = band;
    canvas
      ..save()
      ..clipRect(viewportRect.shift(offset))
      ..drawPath(
        _selectionPath(selection, radius).shift(offset),
        Paint()
          ..color = color
          ..isAntiAlias = radius > 0,
      )
      ..restore();
  }

  Path _selectionPath(TextRange selection, double radius) {
    final path = Path();
    final roundedRects = radius > 0 ? <Rect>[] : null;
    Rect? block;
    for (final line in _scope.lines.values) {
      if (!line.hasViewportOffset) continue;
      final transform = line.getTransformTo(this);
      // Canvas 裁剪只能省去屏外绘制；先剔除缓存窗口里的屏外行，
      // 才能避免为这些行查询文字选框、构造色带与分配矩形。
      final bounds = MatrixUtils.transformRect(transform, Offset.zero & line.size);
      if (!bounds.isFinite || !bounds.overlaps(viewportRect)) continue;
      final bands = line.selectionBands(
        selection,
        clip: MatrixUtils.transformRect(Matrix4.inverted(transform), viewportRect),
      );
      if (bands == null) continue;
      if (bands.fillsLine && roundedRects == null) {
        final rect = MatrixUtils.transformRect(transform, bands.rects.single);
        if (rect.isFinite) block = block == null ? rect : block.expandToInclude(rect);
      } else {
        for (final rect in bands.rects) {
          final bounds = MatrixUtils.transformRect(transform, rect);
          if (bounds.isFinite && bounds.overlaps(viewportRect)) {
            if (roundedRects == null) {
              path.addRect(bounds);
            } else {
              roundedRects.add(bounds);
            }
          }
        }
      }
    }
    // 相邻整行并成一块，全部矩形一次填充，半透明底色不会叠深。
    if (block != null) path.addRect(block);
    return roundedRects == null ? path : roundedSelectionPath(roundedRects, radius);
  }
}

/// 正文行列表外的内容内边距：取共享状态里布局节点写入的值，变化时自行重排，不必重建行列表。
class EditableContentPadding extends SingleChildRenderObjectWidget {
  const EditableContentPadding({super.key, required this.scope, required Widget sliver}) : super(child: sliver);

  final EditableScope scope;

  @override
  RenderEditableContentPadding createRenderObject(BuildContext context) => RenderEditableContentPadding(scope);

  @override
  void updateRenderObject(BuildContext context, RenderEditableContentPadding renderObject) =>
      renderObject.scope = scope;
}

class RenderEditableContentPadding extends RenderSliverEdgeInsetsPadding {
  RenderEditableContentPadding(this._scope);

  EditableScope _scope;

  set scope(EditableScope value) {
    if (identical(value, _scope)) return;
    if (attached) _scope.contentPadding.removeListener(markNeedsLayout);
    _scope = value;
    if (attached) value.contentPadding.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  @override
  EdgeInsets get resolvedPadding => _scope.contentPadding.value;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scope.contentPadding.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _scope.contentPadding.removeListener(markNeedsLayout);
    super.detach();
  }
}
