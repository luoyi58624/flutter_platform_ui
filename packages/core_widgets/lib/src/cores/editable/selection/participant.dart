import 'package:flutter/rendering.dart';

import '../../selection/core/core.dart' show SelectionCaretGeometry, SelectionContent, SelectionParticipant;
import '../document/edit_buffer.dart';
import '../rendering/line.dart';
import 'navigation.dart';

/// 编辑器在文档中的唯一成员，不把每一行登记成参与者。
///
/// 只读正文按全文偏移参与：全选取整段全文，复制直接读编辑器文本，高亮只从已挂载的行计算；
/// 未挂载的端点贴在视口外侧，句柄据此判定不可见。普通输入框整体作为一个原子位置：长度 1，
/// 只提供框前、框后两个位置，文档拖过时整体高亮并复制当前值。
/// 根持有的范围经 [EditableScope.documentSelection] 推给连续色带，与编辑器自己的选区互不读写。

final class EditableDocumentParticipant extends SelectionParticipant {
  /// 创建；各项按当前编辑器状态动态读取。
  EditableDocumentParticipant({
    required this.box,
    required this.scopeOf,
    required this.viewportOf,
    required this.atomicOf,
    required this.participatesOf,
  });

  @override
  final RenderBox box;

  /// 行与配置的共享状态。
  final EditableScope Function() scopeOf;

  /// 正文视口在 [box] 内的矩形。
  final Rect Function() viewportOf;

  /// 是否为可编辑输入框（整体参与）。
  final bool Function() atomicOf;

  /// 是否参与外层文档（密码输入框、禁用交互时不参与）。
  final bool Function() participatesOf;

  late final _EditableDocumentContent _content = _EditableDocumentContent(this);

  EditableScope get _scope => scopeOf();

  @override
  SelectionContent get selectionContent => _content;

  // 正文行在编辑器自己的滚动视口内；没有已挂载的行时退回编辑器本身。
  @override
  RenderObject get selectionScrollSource {
    for (final line in _scope.lines.values) {
      if (line.attached) return line;
    }
    return box;
  }

  @override
  bool get selectionIsAtomic => atomicOf();

  @override
  bool get participatesInSelection => participatesOf();

  @override
  TextDirection get selectionTextDirection => _scope.config.direction;

  int _textOffset(int edge) => selectionIsAtomic && edge > 0 ? _scope.buffer.length : edge;

  /// 文档范围按全文偏移报告：输入框整体选中时为整个当前值。
  @override
  TextRange? get currentSelectionRange => documentRange;

  /// 文档选区在全文中的范围，没有选中文字时为 null。
  TextRange? get documentRange {
    final range = super.currentSelectionRange;
    if (range == null) return null;
    final start = _textOffset(range.start);
    final end = _textOffset(range.end);
    return start < end ? TextRange(start: start, end: end) : null;
  }

  @override
  void didChangeSelectionRange() => syncDocumentSelection();

  /// 把根持有的范围推给连续色带。
  void syncDocumentSelection() => _scope.documentSelection = documentRange;

  /// 文档高亮是否覆盖 [box] 本地坐标中的点。
  bool documentSelectionContains(Offset local) {
    final range = super.currentSelectionRange;
    return range != null && _content.selectionPaintRectsForRange(range).any((rect) => rect.contains(local));
  }
}

final class _EditableDocumentContent extends SelectionContent {
  _EditableDocumentContent(this.owner);

  final EditableDocumentParticipant owner;

  EditableScope get _scope => owner._scope;
  EditBuffer get _buffer => _scope.buffer;
  bool get _atomic => owner.selectionIsAtomic;
  RenderBox get _box => owner.box;
  EditableSelectionNavigation get _navigation => EditableSelectionNavigation(_scope);

  @override
  int get selectionTextLength => _atomic ? 1 : _buffer.length;

  @override
  Rect? get selectionHitTestBounds => owner.viewportOf();

  @override
  Rect? get selectionEndpointClip => owner.viewportOf();

  @override
  bool selectionContainsLocalPosition(Offset localPosition) => owner.viewportOf().contains(localPosition);

  /// 正文上方贴到全文开头、下方贴到全文结尾，未挂载的行也随之进入选区；
  /// 纵向落在视口内时取同一高度上最近的字符。
  @override
  int selectionOffsetForLocalPosition(Offset localPosition, {required double fallbackHalfWidth}) {
    final viewport = owner.viewportOf();
    if (localPosition.dy < viewport.top) return 0;
    if (localPosition.dy >= viewport.bottom) return selectionTextLength;
    if (_atomic) return localPosition.dx < viewport.center.dx ? 0 : 1;
    final clamped = Offset(localPosition.dx.clamp(viewport.left, viewport.right), localPosition.dy);
    return _scope.positionAtGlobal(_box.localToGlobal(clamped))?.offset ?? 0;
  }

  @override
  TextRange selectionWordBoundaryAt(int offset) =>
      _atomic ? const TextRange(start: 0, end: 1) : _navigation.wordRange(TextPosition(offset: offset));

  // 整条逻辑行连同行尾换行符，与编辑器三击使用同一个内容查询。
  @override
  TextRange selectionParagraphBoundaryAt(int offset) => _atomic
      ? const TextRange(start: 0, end: 1)
      : _navigation.logicalLineRange(TextPosition(offset: offset), includeNewline: true);

  @override
  String selectionTextForRange(TextRange range) {
    final length = _buffer.length;
    final start = owner._textOffset(range.start).clamp(0, length);
    final end = owner._textOffset(range.end).clamp(0, length);
    if (start >= end) return '';
    final text = _buffer.getText(start, end);
    final mask = _scope.config.obscuringCharacter;
    return mask == null ? text : mask * text.length;
  }

  @override
  SelectionCaretGeometry? selectionCaretGeometryAt(int offset) {
    if (!_box.hasSize) return null;
    final rect = _caretRect(owner._textOffset(offset).clamp(0, _buffer.length), TextAffinity.downstream);
    return SelectionCaretGeometry(position: rect.topLeft, lineHeight: rect.height);
  }

  @override
  List<Rect> selectionPaintRectsForRange(TextRange range) =>
      _rects(owner._textOffset(range.start), owner._textOffset(range.end));

  // 连续色带由编辑器在正文下方统一绘制。
  @override
  void paintSelectionRange(Canvas canvas, Offset offset, TextRange range, Color color, {required Size nodeSize}) {}

  // 端点的光标矩形，本节点坐标；所在行未挂载时按行序贴到视口上方或下方。
  Rect _caretRect(int offset, TextAffinity affinity) {
    final index = _buffer.lineAtOffset(offset);
    final line = _scope.lines[index];
    if (line != null && line.hasViewportOffset) {
      final layout = line.lineLayout;
      return MatrixUtils.transformRect(line.getTransformTo(_box), layout.caretRect(offset - layout.start, affinity, 0));
    }
    var first = -1;
    var height = 0.0;
    for (final mounted in _scope.lines.values) {
      if (!mounted.hasViewportOffset) continue;
      if (first < 0 || mounted.index < first) first = mounted.index;
      height = mounted.lineLayout.rowHeight;
    }
    final viewport = owner.viewportOf();
    final x = _scope.config.direction == TextDirection.rtl ? viewport.right : viewport.left;
    final top = first >= 0 && index > first ? viewport.bottom : viewport.top - height;
    return Rect.fromLTWH(x, top, 0, height);
  }

  List<Rect> _rects(int from, int to) {
    if (from >= to || !_box.hasSize) return const [];
    final viewport = owner.viewportOf();
    final selection = TextRange(start: from, end: to);
    final result = <Rect>[];
    for (final line in _scope.lines.values) {
      if (!line.hasViewportOffset) continue;
      final transform = line.getTransformTo(_box);
      final clip = MatrixUtils.transformRect(Matrix4.inverted(transform), viewport);
      if (clip.bottom <= 0 || clip.top >= line.size.height) continue;
      final bands = line.selectionBands(selection, clip: clip);
      if (bands == null) continue;
      for (final box in bands.rects) {
        final rect = MatrixUtils.transformRect(transform, box).intersect(viewport);
        if (!rect.isEmpty) result.add(rect);
      }
    }
    return result;
  }
}
