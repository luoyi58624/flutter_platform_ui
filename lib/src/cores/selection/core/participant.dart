part of 'core.dart';

/// 为 selection 树下降提供与 paint/hitTest 一致的子节点访问序。
@internal
abstract interface class SelectionPaintOrderChildren {
  /// 按从底到顶的视觉绘制顺序访问 selection 逻辑子节点。
  @internal
  void visitSelectionChildrenInPaintOrder(RenderObjectVisitor visitor);
}

/// 选区端点在参与者本地坐标系中的 caret 几何。用于移动端 handles / magnifier 定位。
@immutable
class SelectionCaretGeometry {
  /// 创建。
  const SelectionCaretGeometry({required this.position, required this.lineHeight});

  /// caret 顶部位置（参与者本地坐标）。
  final Offset position;

  /// 该 offset 所在行的高度。<= 0 表示无法测量。
  final double lineHeight;
}

/// 选区端点所在**行**的几何（参与者本地坐标），用于移动端 magnifier 的
/// AOSP 行锁定 / 行内钳制 / 40dp dismiss / 大字禁用逻辑。
///
/// `lineTop` + `lineHeight` 定位垂直带、`lineLeft` / `lineRight` 定位水平范围。
/// 精确来源：文本参与者的 [TextPainter.computeLineMetrics] / IFC line metrics；
/// box 原子参与者退化为"整盒即一行"。null = 暂不可用（painter 未就绪 / atomic
/// 且未提供）。
@immutable
class SelectionLineGeometry {
  /// 创建。
  const SelectionLineGeometry({
    required this.lineTop,
    required this.lineHeight,
    required this.lineLeft,
    required this.lineRight,
  });

  /// 该 offset 所在行的顶端（本地系）。
  final double lineTop;

  /// 该行高度。
  final double lineHeight;

  /// 该行内容左边界（本地系）。
  final double lineLeft;

  /// 该行内容右边界（本地系）。
  final double lineRight;
}

/// 沿当前渲染父链查找禁止文字选择的硬边界。
bool selectionTextIsBlocked(RenderObject source) {
  for (RenderObject? node = source; node != null; node = node.parent) {
    if (node is SelectionTextBlockBoundary) return true;
  }
  return false;
}

/// 文档根向成员提供的登记、范围与外观；成员只回答查询，范围始终从根读取。
@internal
abstract interface class SelectionParticipantRegistrar {
  /// 是否启用。
  bool get selectionEnabled;

  /// 嵌套在已启用文档内时由外层文档处理选择，内容登记到外层文档。
  bool get selectionDefersToAncestor;

  /// 当前是否正在拖选。
  bool get isSelectionDragging;

  /// 当前选中背景色。
  Color get selectionColor;

  /// 当前选中文本色。null 表示保持原文本颜色。
  Color? get selectionTextColor;

  /// 登记成员；同一成员重复登记只在结构可能变化时刷新文档序。
  void registerSelectionParticipant(SelectionParticipant participant);

  /// 撤下成员，常驻成员的端点移到相邻成员。
  void unregisterSelectionParticipant(SelectionParticipant participant);

  /// 成员当前的非空选中范围；未选中时为 null。
  TextRange? selectionRangeOf(SelectionParticipant participant);

  /// 是否选中了本成员之后的段落换行，仅用于绘制，不扩展真实字符范围。
  bool selectionIncludesTrailingBreakOf(SelectionParticipant participant);

  /// 成员内容原地变化；[replaced] 表示原有偏移整体失效，持有端点的选区随之撤下。
  void selectionParticipantContentChanged(SelectionParticipant participant, {required bool replaced});

  /// 成员身份不变，仅显示文字整串替换；调整其内部端点，保留跨过它的连续范围。
  void selectionParticipantTextReplaced(SelectionParticipant participant);

  /// 显示策略切换时，将已解绑的选中成员还原为源文快照。
  void restoreSelectionTextSnapshots();

  /// 成员内部几何变化（例如自身滚动或祖先视觉变换），端点与附属层需要重新定位。
  void selectionParticipantGeometryChanged(SelectionParticipant participant);
}

/// 按当前子树访问参与者，排除测量与滚动装饰节点。
void visitSelectionChildren(RenderObject node, RenderObjectVisitor visitor) {
  if (node is SelectionPaintOrderChildren) {
    (node as SelectionPaintOrderChildren).visitSelectionChildrenInPaintOrder(visitor);
  } else {
    node.visitChildren(visitor);
  }
}

/// 把 [node] 的视觉坐标映射到任意同一 PipelineOwner 下的 [target]。
///
/// 同一 PipelineOwner 即共享 visual tree，直接使用 Flutter 的共同祖先变换算法。
Matrix4? selectionVisualTransformTo(RenderObject node, RenderObject target) {
  if (identical(node, target)) return Matrix4.identity();
  if (!node.attached || !target.attached || !identical(node.owner, target.owner)) return null;
  return node.getTransformTo(target);
}

/// 节点上显式声明的 userSelect（参与者宿主 / 纯容器 [ElRenderView]）。
ElUserSelect? _declaredUserSelectOf(RenderObject node) {
  final participant = selectionParticipantOf(node);
  if (participant != null) return participant.selectionStyle?.userSelect;
  if (node is ElRenderView) return node.style?.userSelect;
  return null;
}

/// 按实际命中路径解析选区手势是否允许从 [source] 起手。
///
/// `userSelect` 不进级联：自下而上遇到的最近显式值决胜，`none`
/// 拒绝武装选区，`text/all` 允许局部抵消外层 `none`。
@internal
bool selectionGestureCanStartFrom(RenderObject source, {required RenderObject boundary}) {
  if (selectionTextIsBlocked(source)) return false;
  RenderObject? node = source;
  while (node != null && !identical(node, boundary)) {
    switch (_declaredUserSelectOf(node)) {
      case ElUserSelect.none:
        return false;
      case ElUserSelect.text:
      case ElUserSelect.all:
        return true;
      case ElUserSelect.auto:
      case null:
        break;
    }
    node = node.parent;
  }
  return true;
}

/// 选区内容适配：长度 / offset / 词边界 / 拷贝 / 几何 / 绘制。
///
/// [SelectionParticipant] 只引用本对象，不必在每个 Render 子类上重写一排方法。
/// 文本走实现本接口的引擎（如 [TextEngine]）；图片 走 [AtomicSelectionContent]。
abstract class SelectionContent {
  /// 内容类型。
  SelectionContentKind get selectionContentKind => SelectionContentKind.text;

  /// 可选择逻辑长度。
  int get selectionTextLength;

  /// 本地坐标 → 逻辑 offset。[fallbackHalfWidth] 在 painter 未就绪时作半宽分界。
  int selectionOffsetForLocalPosition(Offset localPosition, {required double fallbackHalfWidth});

  /// 词边界。
  TextRange selectionWordBoundaryAt(int offset);

  /// 选区纯文本。
  String selectionTextForRange(TextRange range);

  /// 内容末尾是否形成段落边界；由父段落排版的内联文字不额外补换行色块。
  bool get selectionAddsParagraphBreak => true;

  /// 原文的字素边界；复制文本过滤零宽字符等内容时，适配器必须保留原始偏移。
  CharacterBoundary get selectionCharacterBoundary =>
      CharacterBoundary(selectionTextForRange(TextRange(start: 0, end: selectionTextLength)));

  /// 离屏后仍可按原偏移读取文本；快照只保留文本，不持有内容引擎或渲染对象。
  SelectionTextSnapshot captureSelectionText() {
    final length = selectionTextLength;
    final text = selectionTextForRange(TextRange(start: 0, end: length));
    return (
      length: length,
      textForRange: length == 1 ? (_) => text : (range) => text.substring(range.start, range.end),
    );
  }

  /// 显示值与源文不同时，供虚拟成员在显示策略切换后离屏回退；不得持有宿主或订阅。
  SelectionTextSnapshot? captureSelectionSource() => null;

  /// caret 几何；null = 暂不可用。
  SelectionCaretGeometry? selectionCaretGeometryAt(int offset) => null;

  /// 行几何；默认由 caret 退化。
  SelectionLineGeometry? selectionLineGeometryAt(int offset, {required double fallbackWidth}) {
    final caret = selectionCaretGeometryAt(offset);
    if (caret == null) return null;
    return SelectionLineGeometry(
      lineTop: caret.position.dy,
      lineHeight: caret.lineHeight,
      lineLeft: 0,
      lineRight: fallbackWidth,
    );
  }

  /// 选区背景矩形。
  List<Rect> selectionPaintRectsForRange(TextRange range) => const <Rect>[];

  /// 节点内修正后的选区矩形（如 clamp 到 nodeSize）。
  List<Rect> adjustedSelectionPaintRectsForRange(TextRange range, {required Size nodeSize}) {
    return selectionPaintRectsForRange(range);
  }

  /// 绘制选区色块。
  void paintSelectionRange(Canvas canvas, Offset offset, TextRange range, Color color, {required Size nodeSize});

  /// 段落边界，默认整段内容。
  TextRange selectionParagraphBoundaryAt(int offset) => TextRange(start: 0, end: selectionTextLength);

  /// 端点句柄的可见范围（本地坐标）；内容自己裁剪内部滚动时提供，null 表示只受祖先裁剪。
  Rect? get selectionEndpointClip => null;

  /// 命中粗边界；null 表示由参与者用整盒兜底。
  Rect? get selectionHitTestBounds => null;

  /// 是否命中可选内容。
  bool selectionContainsLocalPosition(Offset localPosition) {
    final bounds = selectionHitTestBounds;
    if (bounds == null) return true;
    return bounds.contains(localPosition);
  }
}

/// 虚拟成员解绑时保存的可复制文本以及原逻辑长度。
typedef SelectionTextSnapshot = ({int length, String Function(TextRange) textForRange});

/// 整盒原子选区（图片 等）：逻辑长度通常为 1，选中即整盒。
final class AtomicSelectionContent extends SelectionContent {
  /// 创建。
  AtomicSelectionContent({
    required this.selectionContentKind,
    required this.sizeOf,
    required this.plainTextOf,
    this.lengthOf,
    this.onPaint,
  });

  @override
  final SelectionContentKind selectionContentKind;

  /// 当前盒尺寸。
  final Size Function() sizeOf;

  /// 复制用纯文本。
  final String Function() plainTextOf;

  /// 逻辑长度；默认 1。
  final int Function()? lengthOf;

  /// 自定义绘制；null 则整盒铺色。
  final void Function(Canvas canvas, Offset offset, TextRange range, Color color, Size size)? onPaint;

  @override
  int get selectionTextLength => lengthOf?.call() ?? 1;

  @override
  Rect? get selectionHitTestBounds {
    final s = sizeOf();
    if (s.isEmpty) return Rect.zero;
    return Offset.zero & s;
  }

  @override
  bool selectionContainsLocalPosition(Offset localPosition) {
    return selectionHitTestBounds?.contains(localPosition) ?? false;
  }

  @override
  int selectionOffsetForLocalPosition(Offset localPosition, {required double fallbackHalfWidth}) {
    if (selectionTextLength == 0) return 0;
    final width = math.max(sizeOf().width, 1.0);
    return localPosition.dx < width / 2 ? 0 : 1;
  }

  @override
  TextRange selectionWordBoundaryAt(int offset) {
    return selectionTextLength == 0 ? TextRange.empty : const TextRange(start: 0, end: 1);
  }

  @override
  String selectionTextForRange(TextRange range) {
    if (_isCollapsed(range)) return '';
    return plainTextOf();
  }

  @override
  SelectionLineGeometry? selectionLineGeometryAt(int offset, {required double fallbackWidth}) {
    if (selectionTextLength == 0) return null;
    final s = sizeOf();
    if (s.isEmpty) return null;
    return SelectionLineGeometry(lineTop: 0, lineHeight: s.height, lineLeft: 0, lineRight: s.width);
  }

  @override
  List<Rect> selectionPaintRectsForRange(TextRange range) {
    if (_isCollapsed(range)) return const <Rect>[];
    final s = sizeOf();
    if (s.isEmpty) return const <Rect>[];
    return <Rect>[Offset.zero & s];
  }

  @override
  void paintSelectionRange(Canvas canvas, Offset offset, TextRange range, Color color, {required Size nodeSize}) {
    if (_isCollapsed(range)) return;
    final s = sizeOf();
    if (s.isEmpty) return;
    final paint = onPaint;
    if (paint != null) {
      paint(canvas, offset, range, color, s);
      return;
    }
    canvas.drawRect(offset & s, Paint()..color = color);
  }

  bool _isCollapsed(TextRange range) {
    return selectionTextLength == 0 || range.isCollapsed || range.end <= 0 || range.start >= 1;
  }
}

/// RenderObject 上可选的选区参与者挂点（容器可不实现 / 返回 null）。
abstract interface class SelectionParticipantHost {
  /// 当前节点绑定的选区参与者；null = 不参与选中。
  SelectionParticipant? get selectionParticipant;
}

/// 只在找到文档根时才创建参与者的宿主；重新解析归属时由它决定是否创建。
abstract interface class LazySelectionParticipantHost implements SelectionParticipantHost {
  /// 按当前挂载位置创建、重挂或撤下参与者。
  void syncSelectionParticipation();
}

/// 从 render 节点取选区参与者。
SelectionParticipant? selectionParticipantOf(RenderObject node) {
  if (node is ElRenderView) {
    final content = node.content;
    if (content is SelectionParticipantHost) return (content as SelectionParticipantHost).selectionParticipant;
  }
  if (node is SelectionParticipantHost) {
    return (node as SelectionParticipantHost).selectionParticipant;
  }
  return null;
}

/// 从一批 RenderObject 及其真实渲染后代收集选区参与者，自动去重（测试 / 调试用）。
Iterable<SelectionParticipant> selectionParticipantsOf(Iterable<RenderObject> nodes) sync* {
  final seen = Set<RenderObject>.identity();
  Iterable<SelectionParticipant> visit(RenderObject node) sync* {
    if (!seen.add(node)) return;
    final participant = selectionParticipantOf(node);
    if (participant != null) yield participant;
    final children = <RenderObject>[];
    visitSelectionChildren(node, children.add);
    for (final child in children) {
      yield* visit(child);
    }
  }

  for (final node in nodes) {
    // 表格等直接持有 Render 子节点的宿主也属于真实选区树。
    yield* visit(node);
  }
}

/// 在 userSelect 或 enabled 变化后重新解析子树内容的归属，独立文档根自行负责其内容。
void reattachSelectionParticipantsInSubtree(RenderObject root) {
  void visit(RenderObject node) {
    // 嵌套根的内容归外层，随外层一起重挂；独立文档根的内容由它自己重挂。
    if (!identical(node, root) &&
        node is SelectionParticipantRegistrar &&
        !(node as SelectionParticipantRegistrar).selectionDefersToAncestor) {
      return;
    }
    final host = node is ElRenderView ? node.content : node;
    if (host is LazySelectionParticipantHost) {
      host.syncSelectionParticipation();
    } else {
      selectionParticipantOf(node)?.reattachSelectionRoot();
    }
    visitSelectionChildren(node, visit);
  }

  visit(root);
}

/// [node] 上方是否有收内容的启用文档根；用于延迟创建参与者，只读父链不分配对象。
bool hasSelectionRegistrarAbove(RenderObject node) {
  for (RenderObject? current = node.parent; current != null; current = current.parent) {
    if (current is SelectionBoundary) return false;
    if (current is SelectionParticipantRegistrar) {
      final root = current as SelectionParticipantRegistrar;
      if (root.selectionDefersToAncestor) continue;
      return root.selectionEnabled;
    }
  }
  return false;
}

/// 文档中的一个内容成员（**不是** RenderBox mixin），只回答查询。
///
/// 挂载时沿渲染父链找到所属的最外层文档根并登记；范围、端点与选中状态都由根持有，
/// 绘制时经 [currentSelectionRange] 从根读取。几何 / 变换走 [box]；内容走 [selectionContent]。
abstract class SelectionParticipant {
  /// 绑定的渲染盒（变换、尺寸、markNeedsPaint）。
  RenderBox get box;

  /// 端点所在的滚动链起点：自带内部滚动的内容（只读编辑器）返回滚动区内的节点，
  /// 边缘自动滚动与句柄跟随才能触达内部视口。
  RenderObject get selectionScrollSource => box;

  /// 内容适配；null = 无选择内容（长度 0）。
  SelectionContent? get selectionContent;

  SelectionParticipantRegistrar? _registrar;
  RenderObject? _userSelectAllScopeRoot;
  bool _detachPending = false;
  bool _orderStale = true;
  bool _disposed = false;
  List<({ElRenderView source, CascadeBridgeChanges changes, VoidCallback listener})>? _viewSources;

  /// 当前登记的文档根；null = 不参与任何文档。
  SelectionParticipantRegistrar? get registrar => _registrar;

  /// 当前文档的外观与手势宿主，与 [registrar] 相同。
  SelectionParticipantRegistrar? get selectionAppearance => _registrar;

  /// 本参与者是否注册在 [root] 下。
  bool isAttachedToSelectionRoot(SelectionParticipantRegistrar root) => identical(_registrar, root);

  /// 是否已挂到启用中的选区根。
  bool get hasEnabledSelectionRoot => _registrar != null;

  /// 文档跨过独立输入框时只能选择整个值：长度为 1，只提供框前、框后两个位置。
  bool get selectionIsAtomic => false;

  /// 根是否需要重新确定本成员的文档序（挂载位置可能变化）。
  bool takeSelectionOrderStale() {
    final stale = _orderStale;
    _orderStale = false;
    return stale;
  }

  /// **ElUserSelect.all** 作用域根；null = 不在 all 作用域内。
  RenderObject? get userSelectAllScopeRoot => _userSelectAllScopeRoot;

  /// 根持有的当前非空范围；未选中时为 null。
  TextRange? get currentSelectionRange => _disposed ? null : _registrar?.selectionRangeOf(this);

  /// 当前范围是否跨过本成员末尾的段落换行。
  bool get selectionIncludesTrailingBreak =>
      !_disposed && (_registrar?.selectionIncludesTrailingBreakOf(this) ?? false);

  /// 根改变了本成员的范围；默认只重绘宿主，自绘色带的宿主可改为推送范围。
  void didChangeSelectionRange() {
    if (!_disposed) box.markNeedsPaint();
  }

  /// 内容原地更新时通知文档；[replaced] 表示原有偏移整体失效，持有端点的选区随之撤下。
  void notifySelectionContentChanged({bool replaced = false}) {
    if (_disposed) return;
    _registrar?.selectionParticipantContentChanged(this, replaced: replaced);
  }

  /// 整串改写显示文本，按 DOM 的 replaceData 规则处理位置，不视为换绑成员。
  void notifySelectionTextReplaced() {
    if (_disposed) return;
    _registrar?.selectionParticipantTextReplaced(this);
  }

  /// 内部滚动等只移动几何的变化：端点与附属层在帧尾重新定位。
  void notifySelectionGeometryChanged() {
    if (!_disposed) _registrar?.selectionParticipantGeometryChanged(this);
  }

  /// 释放登记与祖先订阅。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _unbindViewSources();
    _drop();
  }

  void _unbindViewSources() {
    for (final binding in _viewSources ?? const []) {
      binding.changes.removeListener(binding.listener);
    }
    _viewSources = null;
  }

  // 由真实参与者订阅祖先，纯容器只发布通用变化，不保存或遍历选区状态。
  void _syncViewSources(bool bound) {
    if (!bound) {
      _unbindViewSources();
      return;
    }
    final sources = <ElRenderView>{};
    for (RenderObject? node = box; node != null; node = node.parent) {
      if (node is ElRenderView) sources.add(node);
    }
    if (box is ElRenderView) {
      for (ElRenderView? node = box as ElRenderView; node != null; node = node.internalStyleParent) {
        sources.add(node);
      }
    }
    final current = _viewSources;
    if (current != null &&
        current.length == sources.length &&
        current.every((binding) => sources.contains(binding.source))) {
      return;
    }
    _unbindViewSources();
    final bindings = _viewSources = [];
    for (final source in sources) {
      final changes = source.ensureCascadeBridgeChanges();
      var geometryRevision = changes.geometryRevision;
      void listener() {
        if (_disposed || !box.attached) return;
        if (geometryRevision != changes.geometryRevision) {
          geometryRevision = changes.geometryRevision;
          notifySelectionGeometryChanged();
        } else {
          reattachSelectionRoot();
          box.markNeedsPaint();
        }
      }

      changes.addListener(listener);
      bindings.add((source: source, changes: changes, listener: listener));
    }
  }

  /// 最近一次 hitTest 是否命中可选文本字形（I-beam）。
  bool get lastHitShowsSelectableTextCursor => false;

  /// 是否作为一个独立选区参与者注册。
  bool get participatesInSelection => true;

  /// 父级选区是否正在拖选。
  bool get isParentSelectionDragging => _registrar?.isSelectionDragging ?? false;

  /// 当前选中背景色（root 兜底通道：root 推、参与者读）。
  Color get selectionColor => _registrar?.selectionColor ?? const Color(0x553B82F6);

  /// 当前选中文本色（root 兜底通道）。
  Color? get selectionTextColor => _registrar?.selectionTextColor;

  /// 宿主 `selection` 伪类的提取结果；null = 宿主未接入（等价 empty）。
  OnSelectionPaint? get selectionPaint => null;

  /// 本参与者的**有效**选中背景色：宿主 selection 声明优先，未声明整对
  /// 回退 root 兜底（[selectionColor]）。paint / handle 消费本 getter。
  Color get effectiveSelectionBgColor {
    final paint = selectionPaint;
    if (paint != null && !paint.isEmpty) return paint.bgColor ?? selectionColor;
    return selectionColor;
  }

  /// 本参与者的**有效**选中文字色。
  ///
  /// 已解析的选区声明只有背景时保留原文字色；无选区声明时使用根的默认字色。
  Color? get effectiveSelectionTextColor {
    final paint = selectionPaint;
    if (paint != null && !paint.isEmpty) return paint.color;
    return selectionTextColor;
  }

  /// 文本方向。
  TextDirection get selectionTextDirection => TextDirection.ltr;

  /// 当前节点样式。
  ElStyle? get selectionStyle => null;

  /// 对应的 widget 节点。
  Object? get selectionNode => null;

  // --- box 转发（选区 root 大量按 RenderBox 语义调用）------------------------

  bool get attached => box.attached;
  bool get hasSize => box.hasSize;
  Size get size => box.size;
  bool get debugNeedsPaint => box.debugNeedsPaint;
  RenderObject? get parent => box.parent;

  void markNeedsPaint() => box.markNeedsPaint();

  Matrix4 getTransformTo(RenderObject? ancestor) => box.getTransformTo(ancestor);

  Offset localToGlobal(Offset point, {RenderObject? ancestor}) => box.localToGlobal(point, ancestor: ancestor);

  SelectionContentKind get selectionContentKind => selectionContent?.selectionContentKind ?? SelectionContentKind.text;

  Rect? get selectionHitTestBounds => selectionContent?.selectionHitTestBounds;

  bool selectionContainsLocalPosition(Offset localPosition) {
    final content = selectionContent;
    if (content != null) {
      final bounds = content.selectionHitTestBounds;
      if (bounds != null) return content.selectionContainsLocalPosition(localPosition);
    }
    return (Offset.zero & size).contains(localPosition);
  }

  /// offset / 行几何用的兜底宽度（文本宿主可用内容盒宽）。
  double get selectionFallbackWidth => size.width;

  int get selectionTextLength => selectionContent?.selectionTextLength ?? 0;

  int selectionOffsetForLocalPosition(Offset localPosition) {
    return selectionContent?.selectionOffsetForLocalPosition(
          localPosition,
          fallbackHalfWidth: selectionFallbackWidth,
        ) ??
        0;
  }

  SelectionCaretGeometry? selectionCaretGeometryAt(int offset) {
    return selectionContent?.selectionCaretGeometryAt(offset);
  }

  SelectionLineGeometry? selectionLineGeometryAt(int offset) {
    final content = selectionContent;
    if (content != null) {
      return content.selectionLineGeometryAt(offset, fallbackWidth: selectionFallbackWidth);
    }
    final caret = selectionCaretGeometryAt(offset);
    if (caret == null) return null;
    return SelectionLineGeometry(
      lineTop: caret.position.dy,
      lineHeight: caret.lineHeight,
      lineLeft: 0,
      lineRight: selectionFallbackWidth,
    );
  }

  TextRange selectionWordBoundaryAt(int offset) {
    return selectionContent?.selectionWordBoundaryAt(offset) ?? TextRange.collapsed(offset);
  }

  TextRange selectionParagraphBoundaryAt(int offset) {
    return selectionContent?.selectionParagraphBoundaryAt(offset) ?? TextRange(start: 0, end: selectionTextLength);
  }

  String selectionTextForRange(TextRange range) {
    return selectionContent?.selectionTextForRange(range) ?? '';
  }

  void paintSelectionRange(Canvas canvas, Offset offset, TextRange range, Color color) {
    selectionContent?.paintSelectionRange(canvas, offset, range, color, nodeSize: size);
  }

  List<Rect> selectionPaintRectsForRange(TextRange range) {
    return selectionContent?.selectionPaintRectsForRange(range) ?? const <Rect>[];
  }

  List<Rect> adjustedSelectionPaintRectsForRange(TextRange range) {
    final content = selectionContent;
    return content != null
        ? content.adjustedSelectionPaintRectsForRange(range, nodeSize: size)
        : selectionPaintRectsForRange(range);
  }

  Rect? get selectionEndpointClip => selectionContent?.selectionEndpointClip;

  void cancelSelectionGesture(PointerEvent event) {}

  /// 按当前挂载位置重新解析所属文档并登记；同一文档重复调用只刷新文档序。
  void reattachSelectionRoot() {
    if (_disposed || !box.attached) return;
    _detachPending = false;
    final (:root, :eligible) = _resolveRoot();
    _syncViewSources(root != null);
    final next = eligible ? root : null;
    final previous = _registrar;
    if (!identical(previous, next)) {
      _registrar = next;
      _orderStale = true;
      previous?.unregisterSelectionParticipant(this);
    }
    next?.registerSelectionParticipant(this);
  }

  /// 卸载时撤下登记；整个文档同帧重挂（例如预测返回）时保留，帧尾仍未挂回再撤下。
  void detachFromSelectionRoot() {
    _unbindViewSources();
    final registrar = _registrar;
    if (registrar == null) return;
    _orderStale = true;
    if (registrar is RenderObject && !(registrar as RenderObject).attached) {
      if (_detachPending) return;
      _detachPending = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_detachPending) return;
        _detachPending = false;
        if (!_disposed && !box.attached) _drop();
      });
      return;
    }
    _drop();
  }

  void _drop() {
    _detachPending = false;
    final registrar = _registrar;
    _registrar = null;
    _userSelectAllScopeRoot = null;
    registrar?.unregisterSelectionParticipant(this);
  }

  /// 沿渲染父链找所属文档：禁选边界截断，嵌套根让位给外层，禁用根不收内容。
  ///
  /// `userSelect` 不进级联：自下而上最近的显式值决定是否参与以及 all 作用域。
  ({SelectionParticipantRegistrar? root, bool eligible}) _resolveRoot() {
    _userSelectAllScopeRoot = null;
    var eligible = participatesInSelection;
    var resolved = !eligible;
    RenderObject? scope;
    void declare(ElUserSelect? value, RenderObject node) {
      switch (value) {
        case ElUserSelect.none:
          eligible = false;
          resolved = true;
        case ElUserSelect.text:
          resolved = true;
        case ElUserSelect.all:
          resolved = true;
          scope = node;
        case ElUserSelect.auto:
        case null:
          break;
      }
    }

    if (!resolved) declare(selectionStyle?.userSelect, box);
    for (RenderObject? node = box.parent; node != null; node = node.parent) {
      if (node is SelectionBoundary) return (root: null, eligible: false);
      if (node is SelectionParticipantRegistrar) {
        final root = node as SelectionParticipantRegistrar;
        if (root.selectionDefersToAncestor) continue;
        if (!root.selectionEnabled) return (root: null, eligible: false);
        if (eligible) _userSelectAllScopeRoot = scope;
        return (root: root, eligible: eligible);
      }
      if (!resolved) declare(_declaredUserSelectOf(node), node);
    }
    return (root: null, eligible: false);
  }
}

/// 通用绑定：宿主提供 box、内容和可选开关。
final class BoundSelectionParticipant extends SelectionParticipant {
  /// 创建。
  BoundSelectionParticipant({
    required this.box,
    required this.contentOf,
    this.styleOf,
    this.nodeOf,
    this.participatesOf,
    this.lastHitCursorOf,
    this.textDirectionOf,
    this.fallbackWidthOf,
    this.selectionPaintOf,
  });

  @override
  final RenderBox box;

  /// 动态读取内容（文本 painter / atomic）。
  final SelectionContent? Function() contentOf;

  final ElStyle? Function()? styleOf;
  final Object? Function()? nodeOf;
  final bool Function()? participatesOf;
  final bool Function()? lastHitCursorOf;
  final TextDirection Function()? textDirectionOf;
  final double Function()? fallbackWidthOf;

  /// 宿主 selection 提取回调（宿主自带 memo）；null = 宿主未接入。
  final OnSelectionPaint? Function()? selectionPaintOf;

  @override
  SelectionContent? get selectionContent => contentOf();

  @override
  ElStyle? get selectionStyle => styleOf?.call();

  @override
  OnSelectionPaint? get selectionPaint => selectionPaintOf?.call();

  @override
  Object? get selectionNode => nodeOf?.call();

  @override
  bool get participatesInSelection => participatesOf?.call() ?? true;

  @override
  bool get lastHitShowsSelectableTextCursor => lastHitCursorOf?.call() ?? false;

  @override
  TextDirection get selectionTextDirection => textDirectionOf?.call() ?? TextDirection.ltr;

  @override
  double get selectionFallbackWidth => fallbackWidthOf?.call() ?? size.width;
}

/// `selection` 伪类的选区 overlay paint 槽提取结果。
///
/// 承载选区背景与文字色；selection
/// 里声明的其余字段（含全部 layout 字段）按硬规则静默忽略，零 assert。
class OnSelectionPaint {
  /// 创建提取结果。
  const OnSelectionPaint({this.bgColor, this.color});

  /// 未声明 selection 时的共享空结果。
  static const OnSelectionPaint empty = OnSelectionPaint();

  /// 选区背景色；null = 未声明（消费点回退选区根兜底色）。
  final Color? bgColor;

  /// 选中文字色（仅文本宿主消费）；null = 未声明（保留原文字色或回退兜底）。
  final Color? color;

  /// 两槽均未声明。
  bool get isEmpty => bgColor == null && color == null;
}

/// 从宿主 style 提取 selection 的 paint 槽。
///
/// 层叠语义（对齐 cascade emit 的「后写覆前」）：`base.selection` 先合并，
/// 再按 [selfVariantEntries] 表序对 [stateBits] 命中的变体链 AND 下钻（嵌套
/// 判定与 `StyleSpec.activeVariantsOf` 同构），高优先级变体内的声明覆盖
/// 低优先级；合并走 [ElStyle.merge]（字段级，非整体替换）。
///
/// - [stateBits]：宿主当前状态位（`ElRenderView.internalStateBits`）；无状态
///   机的宿主（图片）传 0 → 只认顶层 `base.selection`。
///
/// **不进 cascade**：本函数只在选区 paint 期由宿主经 [OnSelectionPaintMemo]
/// 调用，range 变化不触发任何 reresolve。
OnSelectionPaint extractOnSelectionPaint(ElStyle? style, {int stateBits = 0}) {
  if (style == null) return OnSelectionPaint.empty;
  ElStyle? merged;
  void visit(ElStyle v) {
    final sel = v.selection;
    if (sel != null) merged = merged == null ? sel : merged!.merge(sel);
    if (stateBits == 0) return;
    for (final entry in selfVariantEntries) {
      if ((stateBits >> entry.$2.index) & 1 == 0) continue;
      final sub = entry.$1(v);
      if (sub != null) visit(sub);
    }
  }

  visit(style);
  final m = merged;
  if (m == null) return OnSelectionPaint.empty;
  final bg = m.bgColor;
  final fg = m.color;
  if (bg == null && fg == null) return OnSelectionPaint.empty;
  return OnSelectionPaint(bgColor: bg, color: fg);
}

/// [extractOnSelectionPaint] 的宿主侧 memo：输入 identity / 值不变时零重算。
///
/// 样式对象或状态位变化才重新提取；拖选重绘复用缓存。
final class OnSelectionPaintMemo {
  ElStyle? _style;
  int _stateBits = 0;
  OnSelectionPaint? _result;

  /// 此前读到的颜色，首次读取前为空。
  OnSelectionPaint? get cached => _result;

  /// 取（必要时重算并缓存）提取结果。
  OnSelectionPaint resolve(ElStyle? style, {int stateBits = 0}) {
    final cached = _result;
    if (cached != null && identical(style, _style) && stateBits == _stateBits) {
      return cached;
    }
    final result = extractOnSelectionPaint(style, stateBits: stateBits);
    _style = style;
    _stateBits = stateBits;
    _result = result;
    return result;
  }
}

/// 选区端点。
enum SelectionHandleSide {
  /// 选区逻辑起点（range.start）。
  start,

  /// 选区逻辑终点（range.end）。
  end,
}

/// 单个端点的全局几何，用于定位 handle / magnifier。
@immutable
class SelectionHandleEndpoint {
  const SelectionHandleEndpoint({
    required this.side,
    required this.globalPosition,
    required this.lineHeight,
    required this.visible,
    required this.textDirection,
    this.handleColor,
  });

  final SelectionHandleSide side;
  final Offset globalPosition;
  final double lineHeight;
  final bool visible;
  final TextDirection textDirection;

  /// 端点所在 participant 的 handle 色（`selection` 有效背景色的不透明版，
  /// 端点各用各色）；null = 回退选区根级 handle 色。参与值相等：色变即
  /// endpoints 通道自然通知 chrome 重绘。
  final Color? handleColor;

  Offset get globalBottom => Offset(globalPosition.dx, globalPosition.dy + lineHeight);

  @override
  bool operator ==(Object other) {
    return other is SelectionHandleEndpoint &&
        other.side == side &&
        other.globalPosition == globalPosition &&
        other.lineHeight == lineHeight &&
        other.visible == visible &&
        other.textDirection == textDirection &&
        other.handleColor == handleColor;
  }

  @override
  int get hashCode => Object.hash(side, globalPosition, lineHeight, visible, textDirection, handleColor);
}

/// 当前正被拖动的端点信息。
@immutable
class SelectionDragInfo {
  const SelectionDragInfo({required this.kind, required this.side, required this.globalPosition});

  final SelectionDragKind kind;
  final SelectionHandleSide? side;
  final Offset globalPosition;

  @override
  bool operator ==(Object other) {
    return other is SelectionDragInfo &&
        other.kind == kind &&
        other.side == side &&
        other.globalPosition == globalPosition;
  }

  @override
  int get hashCode => Object.hash(kind, side, globalPosition);
}

/// 当前选区的拖动来源。
enum SelectionDragKind { longPress, caret, handle }

/// 移动端选区的端点几何快照。null = 无选区。
@immutable
class SelectionEndpointsInfo {
  const SelectionEndpointsInfo({
    required this.start,
    required this.end,
    required this.devicePixelRatio,
    this.dockViewport,
    this.handlesSwapped = false,
    this.isCollapsed = false,
    this.toolbarAnchor,
    this.toolbarEdge,
    this.fieldBounds,
  });

  final SelectionHandleEndpoint start;
  final SelectionHandleEndpoint end;
  final double devicePixelRatio;

  /// 双端离屏时工具条停靠的共同正文视口，使用全局坐标。
  final Rect? dockViewport;

  /// 句柄交叉后交换逻辑角色，原有组件仍跟随原来的触点。
  final bool handlesSwapped;

  /// 折叠选区只显示一只光标水滴，两端仍保留相同的位置。
  final bool isCollapsed;

  /// 内容直接提供的可见工具条锚点，使用全局坐标，不要求暴露背景绘制矩形。
  final Rect? toolbarAnchor;

  /// 工具条停靠正文视口的边缘；为空时按锚点自动选择上下方向。
  final AxisDirection? toolbarEdge;

  /// 正文有效视口的全局边界，供放大镜和控件裁剪使用。
  final Rect? fieldBounds;

  @override
  bool operator ==(Object other) {
    return other is SelectionEndpointsInfo &&
        other.start == start &&
        other.end == end &&
        other.devicePixelRatio == devicePixelRatio &&
        other.dockViewport == dockViewport &&
        other.handlesSwapped == handlesSwapped &&
        other.isCollapsed == isCollapsed &&
        other.toolbarAnchor == toolbarAnchor &&
        other.toolbarEdge == toolbarEdge &&
        other.fieldBounds == fieldBounds;
  }

  @override
  int get hashCode => Object.hash(
    start,
    end,
    devicePixelRatio,
    dockViewport,
    handlesSwapped,
    isCollapsed,
    toolbarAnchor,
    toolbarEdge,
    fieldBounds,
  );
}
