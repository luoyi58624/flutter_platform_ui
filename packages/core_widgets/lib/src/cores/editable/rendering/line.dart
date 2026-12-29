import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle, PlaceholderAlignment;

import 'package:flutter/rendering.dart' hide TextPainter;

import '../../../../flutter_widgets.dart';
import '../../div/text/painter.dart';
import '../../scroll/viewports/virtual/internal/render.dart' show RenderVirtualItems;
import '../document/edit_buffer.dart';
import 'inline.dart';

part 'inline_line.dart';

/// 装配一行文字的呈现，返回内容的纯文本必须与 [text] 一致。
///
/// [start] 是行首在全文中的偏移，[composing] 是与本行相交的组字范围（行内偏移）。
/// 与高亮插件的 buildLine 签名一致，可以直接传入；自定义编辑 State 可覆写 spanBuilder 接入。

typedef EditableSpanBuilder = InlineSpan Function({
  required int line,
  required String text,
  required TextStyle style,
  required int start,
  required TextRange composing,
});

/// 所有行共用的排版与绘制配置。
@immutable
class EditableTextConfig {
  /// 创建排版配置。
  const EditableTextConfig({
    required this.style,
    required this.direction,
    required this.align,
    required this.scaler,
    required this.softWrap,
    this.lineHeight,
    required this.caretColor,
    required this.caretWidth,
    required this.selectionColor,
    required this.selectionTextColor,
    this.selectionExtendToLineEnd = false,
    this.selectionRadius = 0,
    required this.composingUnderline,
    required this.obscuringCharacter,
    this.revealObscuredText = false,
    this.trailing,
    required this.spanBuilder,
    this.growLineForSpans = false,
    this.inlineRules = const {},
  });

  /// 正文基础样式。
  final TextStyle style;

  /// 段落方向。
  final TextDirection direction;

  /// 水平对齐。
  final TextAlign align;

  /// 不换行时各行共用的水平锚点。换行时每行等宽，不需要额外平移。
  double get lineAnchor => softWrap
      ? 0
      : switch (align) {
          .left => 0,
          .right => 1,
          .center => .5,
          .end => direction == .rtl ? 0 : 1,
          .start || .justify => direction == .rtl ? 1 : 0,
        };

  /// 系统文字缩放。
  final TextScaler scaler;

  /// 是否按宽度换行。
  final bool softWrap;

  /// 绝对行高（未缩放的逻辑像素），null 时按正文行高倍数或字体度量。
  final double? lineHeight;

  /// 已解析的光标颜色，也是选区句柄的缺省色；光标本身由编辑器的叠层绘制。
  final Color caretColor;

  /// 已解析的光标宽度，行尾按它留位；光标不可见时同样留位。
  final double caretWidth;

  /// 选区底色。
  final Color selectionColor;

  /// 选中文字颜色。
  final Color? selectionTextColor;

  /// 是否把选中的换行符和完整行铺到行盒边缘。
  final bool selectionExtendToLineEnd;

  /// 选区轮廓圆角，仅影响底色绘制。
  final double selectionRadius;

  /// 是否给组合范围加下划线。
  final bool composingUnderline;

  /// 掩码字符，null 表示显示明文。
  final String? obscuringCharacter;

  /// 短暂显示正文时保持其他操作使用 [obscuringCharacter]，不把明文交给自定义行装配器。
  final bool revealObscuredText;

  /// 段落末尾的不可编辑文字；输入法、选区和剪贴板仍使用正文坐标。
  final ({String text, bool showWhenEmpty})? trailing;

  /// 上层的行装配器。
  final EditableSpanBuilder? spanBuilder;

  /// 仅需要不同字号的多行编辑器选择启用，普通输入和语法高亮不扫描行内样式。
  final bool growLineForSpans;

  /// 当前输入启用的行内组件规则。
  final EditableInlineRules inlineRules;

  /// 影响排版的字段是否相同；行装配器另由各行比较新旧呈现，颜色变化不必整屏重排。
  bool sameLayout(EditableTextConfig other) =>
      style == other.style &&
      direction == other.direction &&
      align == other.align &&
      scaler == other.scaler &&
      softWrap == other.softWrap &&
      lineHeight == other.lineHeight &&
      growLineForSpans == other.growLineForSpans &&
      caretWidth == other.caretWidth &&
      composingUnderline == other.composingUnderline &&
      obscuringCharacter == other.obscuringCharacter &&
      revealObscuredText == other.revealObscuredText &&
      trailing == other.trailing;

  @override
  bool operator ==(Object other) =>
      other is EditableTextConfig &&
      sameLayout(other) &&
      spanBuilder == other.spanBuilder &&
      inlineRules == other.inlineRules &&
      caretColor == other.caretColor &&
      selectionColor == other.selectionColor &&
      selectionExtendToLineEnd == other.selectionExtendToLineEnd &&
      selectionRadius == other.selectionRadius &&
      selectionTextColor == other.selectionTextColor;

  @override
  int get hashCode => Object.hash(style, direction, align, softWrap, lineHeight, caretColor, selectionColor);
}

/// 编辑器与行渲染之间的共享状态：配置、选区显隐和已排版的行。
class EditableScope extends ChangeNotifier {
  /// 创建共享状态。
  EditableScope(this.buffer, this._config) : _lineCount = buffer.lineCount {
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
    // 先于各行注册，行比较新文字前已经换到原文相同的段落。
    buffer.addListener(_reuseShiftedLayouts);
  }

  /// 正文、选区与组字范围。
  final EditBuffer buffer;

  /// 由编辑布局分配、随正文滚动的内容留白。
  final contentPadding = ValueNotifier<EdgeInsets>(EdgeInsets.zero);

  /// 当前排版配置。
  EditableTextConfig get config => _config;
  EditableTextConfig _config;

  String get trailingText {
    final trailing = config.trailing;
    return trailing != null && (buffer.length != 0 || trailing.showWhenEmpty) ? trailing.text : '';
  }

  bool get caretAfterTrailing {
    final caret = buffer.selection;
    return caret.isCollapsed &&
        caret.extentOffset == buffer.length &&
        caret.affinity == TextAffinity.upstream &&
        trailingText.isNotEmpty;
  }

  /// 范围始终只包含可编辑正文，末尾的选区句柄留在只读文字之前。
  TextAffinity rangeEndAffinity(int offset) =>
      offset == buffer.length && trailingText.isNotEmpty ? TextAffinity.downstream : TextAffinity.upstream;

  // --- 行距 -------------------------------------------------------------
  //
  // 基准行距 base 只取决于正文样式、文字缩放、字体代次与绝对行高，按这四项缓存；
  // 实际行距 P 由布局节点写回（[applyLineMetrics]）：通常就是 base，单行定高时取视口高减上下内边距。
  // base 与 P 无关，不会形成布局循环。

  /// 强制行高让每个视觉行等高，高亮等局部样式不会撑开行距；行高取实际行距 [linePitch]。
  StrutStyle get strut {
    _ensureBase();
    if (_pitch <= 0 || (_pitch - _base).abs() < _pitchEpsilon) return _baseStrut!;
    return _strut ??= strutFor(_pitch);
  }

  StrutStyle? _strut;

  /// 按基准行距排版的强制 strut，用于测量自然高度，不受外部定高下的行距影响。
  StrutStyle get baseStrut {
    _ensureBase();
    return _baseStrut!;
  }

  StrutStyle? _baseStrut;

  /// 基准行距（已缩放）：`lineHeight` 优先，其次正文行高倍数，最后字体度量。
  double get baseLineHeight {
    _ensureBase();
    return _base;
  }

  /// 换行的选区标记使用正文空格宽度；复用行高测量时已经排版的空格。
  double get selectionBreakWidth {
    _ensureBase();
    return math.max(1, _probe.width);
  }

  double _base = 0;
  double _baseAscent = 0;
  Object? _baseKey;
  int _fontGeneration = 0;

  /// 实际行距（已缩放），布局前为 0。单行定高时等于行盒高度（视口高减上下内边距）。
  double get linePitch => _pitch;
  double _pitch = 0;
  bool _centered = false;

  /// 单行定高时光标与选区色带在行盒内的位置：顶边偏移与高度，高度取基准行距并贴合基线；
  /// 其余情况，以及行盒不高于基准行距时为 null，取整个行盒。
  ({double inset, double extent})? get caretBand {
    if (!_centered) return null;
    _ensureBase();
    if (_pitch - _base < _pitchEpsilon) return null;
    return _band ??= (inset: _measure(strut).baseline - _baseAscent, extent: _base);
  }

  ({double inset, double extent})? _band;

  static const _pitchEpsilon = 1e-9;
  final TextPainter _probe = TextPainter();

  /// 以正文字体与指定行距合成 strut：字号先解析（缺省 14），排版器只缩放字号不缩放倍数，
  /// 所以倍数取 `pitch / scale(fs)` 后缩放结果恰好是 [pitch]。
  StrutStyle strutFor(double pitch, {bool force = true, double? overrideFontSize}) {
    final style = _config.style;
    final fontSize = overrideFontSize ?? style.fontSize ?? 14;
    return StrutStyle(
      fontFamily: style.fontFamily,
      fontFamilyFallback: style.fontFamilyFallback,
      fontSize: fontSize,
      height: pitch / _config.scaler.scale(fontSize),
      leadingDistribution: style.leadingDistribution ?? TextLeadingDistribution.even,
      fontWeight: style.fontWeight,
      fontStyle: style.fontStyle,
      forceStrutHeight: force,
    );
  }

  /// 只扩大当前逻辑行。使用与正文相同的非线性字号缩放和行高倍数，不能单独放大字形
  /// 却保留原行的基线。普通正文可直接复用共享的 strut。
  StrutStyle _spanStrut(InlineSpan span, StrutStyle fallback) {
    final normal = _config.style.fontSize ?? 14;
    var largest = normal;
    span.visitChildren((child) {
      final size = child.style?.fontSize;
      if (size != null && size.isFinite && size > largest) largest = size;
      return true;
    });
    if (largest == normal) return fallback;
    final scaler = _config.scaler;
    final base = scaler.scale(normal);
    if (base <= 0) return fallback;
    return strutFor(baseLineHeight * scaler.scale(largest) / base, overrideFontSize: largest);
  }

  void _ensureBase() {
    final config = _config;
    final key = (config.style, config.scaler, _fontGeneration, config.lineHeight);
    if (key == _baseKey) return;
    _baseKey = key;
    _strut = null;
    _band = null;
    final lineHeight = config.lineHeight;
    final StrutStyle strut;
    if (lineHeight == null) {
      strut = StrutStyle.fromTextStyle(config.style, forceStrutHeight: true);
    } else {
      // 绝对行高随字号的缩放等比放大，放大字号后文字不会挤出行盒。
      final fontSize = config.style.fontSize ?? 14;
      strut = strutFor(lineHeight * config.scaler.scale(fontSize) / fontSize);
    }
    _baseStrut = strut;
    final metrics = _measure(strut);
    _base = metrics.height;
    _baseAscent = metrics.baseline;
  }

  ({double height, double baseline}) _measure(StrutStyle strut) {
    final config = _config;
    _probe
      ..setText(TextSpan(text: ' ', style: config.style))
      ..textDirection = config.direction
      ..textAlign = config.align
      ..textScaler = config.scaler
      ..strutStyle = strut
      ..layout();
    // 取绘制用的字母基线：行距带小数时 LineMetrics.baseline 按取整后的行盒下沿推算，与字形实际位置不符。
    return (height: _probe.height, baseline: _probe.computeDistanceToActualBaseline(TextBaseline.alphabetic));
  }

  /// 写回布局节点算出的实际行距，返回是否变化；变化时各行与占位文字重新排版。
  ///
  /// [centered] 为 true 时行盒高度就是 [pitch]，文字在其中垂直居中，光标与选区带保持基准行高并贴合基线。
  /// [inlineWidth] 给不换行的行内组件提供实际视口宽度，避免组件与正文宽度相互撑大。
  /// 只能在布局节点的 performLayout 中、经 invokeLayoutCallback 调用。
  bool applyLineMetrics(double pitch, {bool centered = false, double? inlineWidth}) {
    if (!needsLineMetrics(pitch, centered: centered, inlineWidth: inlineWidth)) return false;
    _pitch = pitch;
    _centered = centered;
    _inlineViewportWidth = inlineWidth ?? _inlineViewportWidth;
    _strut = null;
    _band = null;
    _layoutRevision++;
    notifyListeners();
    return true;
  }

  /// [applyLineMetrics] 是否会改变当前行距或行内宽度。
  bool needsLineMetrics(double pitch, {bool centered = false, double? inlineWidth}) =>
      (pitch - _pitch).abs() >= _pitchEpsilon ||
      centered != _centered ||
      (inlineWidth != null && inlineWidth != _inlineViewportWidth);

  double _inlineViewportWidth = double.infinity;

  /// 配置中影响排版的字段每变一次加一。
  int get layoutRevision => _layoutRevision;
  int _layoutRevision = 0;

  /// 行装配器或其数据每变一次加一，各行据此重新装配并比较新旧呈现。
  int get spanRevision => _spanRevision;
  int _spanRevision = 0;

  /// 文字未变、行装配器的结果可能已变时调用，例如高亮完成了后台分析。
  ///
  /// 已排版的行重新装配并比较新旧呈现，仅颜色变化时只重绘，不重新排版。
  void spansChanged() {
    _spanRevision++;
    notifyListeners();
  }

  void _fontsChanged() {
    // Web 回退字体到达后，即使样式和字符串相同，字宽、折行和选区裁剪也可能已经改变。
    _fontGeneration++;
    _layoutRevision++;
    notifyListeners();
  }

  /// 编辑器自身的选区当前是否显示。
  bool get selectionVisible => _selectionVisible;
  bool _selectionVisible = false;

  /// 外层文档落在正文里的选区，全文偏移；没有选中文字时为 null。
  TextRange? get documentSelection => _documentSelection;
  TextRange? _documentSelection;
  set documentSelection(TextRange? value) {
    if (value == _documentSelection) return;
    _documentSelection = value;
    notifyListeners();
  }

  /// 正文当前显示的选区；文档选区优先于编辑器自身的选区。
  TextRange get visibleSelection => _documentSelection ?? (_selectionVisible ? buffer.selection : TextRange.empty);

  /// 行挂载、卸载或重新排版后的通知，选区色带和文档几何据此刷新。
  VoidCallback? onLinesChanged;

  /// 通知行的位置或排版已经变化。
  void markLinesChanged() => onLinesChanged?.call();

  /// 已挂载的行，键为逻辑行号。
  final Map<int, RenderEditableLine> lines = {};

  /// 最近一次行排版使用的宽度，供未挂载行的临时测量沿用。
  double wrapWidth = double.infinity;

  /// 选区起点的句柄锚点；非空时由端点所在行在绘制阶段挂出，句柄逐帧跟随滚动。
  LayerLink? get startHandleLink => _startHandleLink;
  LayerLink? _startHandleLink;

  /// 选区终点的句柄锚点。
  LayerLink? get endHandleLink => _endHandleLink;
  LayerLink? _endHandleLink;

  /// 挂上或撤下句柄锚点。
  void setHandleLinks(LayerLink? start, LayerLink? end) {
    if (identical(start, _startHandleLink) && identical(end, _endHandleLink)) return;
    _startHandleLink = start;
    _endHandleLink = end;
    notifyListeners();
  }

  final EditableLineLayout _scratch = EditableLineLayout();

  /// 同步配置与选区显隐，只在确有变化时通知行重绘或重排。光标由编辑器的叠层绘制，不经过这里。
  void update({EditableTextConfig? config, bool? selectionVisible}) {
    var changed = false;
    if (config != null && config != _config) {
      if (!config.sameLayout(_config)) _layoutRevision++;
      if (config.spanBuilder != _config.spanBuilder) _spanRevision++;
      _config = config;
      changed = true;
    }
    if (selectionVisible != null && selectionVisible != _selectionVisible) {
      _selectionVisible = selectionVisible;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// 返回指定行的排版；未挂载的行用同一份临时排版测量，结果在下次调用前有效。
  EditableLineLayout layoutOf(int line) {
    final mounted = lines[line];
    if (mounted != null && mounted.laidOut) return mounted.lineLayout;
    final width = wrapWidth;
    return _scratch
      ..perform(this, line, minWidth: width.isFinite ? width : 0, maxWidth: _config.softWrap ? width : double.infinity);
  }

  /// 全局坐标命中的全文位置：纵向落在行内的那一行优先，否则取最近的已挂载行；没有挂载行时为 null。
  TextPosition? positionAtGlobal(Offset position) {
    // 回收槽位的 Map 插入顺序不代表正文顺序。这里只整理有效的缓存窗口，
    // 再按逻辑行二分，避免每次指针/自动滚动更新都对所有行反算全局矩阵。
    final mounted = [
      for (final line in lines.values)
        if (line.hasViewportOffset) line,
    ]..sort((a, b) => a.index.compareTo(b.index));
    if (mounted.isEmpty) return null;
    RenderEditableLine? target;
    Offset? local;
    var low = 0, high = mounted.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      final line = mounted[middle];
      final point = line.globalToLocal(position);
      if (point.dy < 0) {
        high = middle;
      } else {
        // 统一比较行顶，找最后一个不高于指针的行；共边时自然落到下一行，
        // 不混用上一行底部与下一行顶部的两次矩阵反算结果。
        low = middle + 1;
        target = line;
        local = point;
      }
    }
    if (target == null) {
      target = mounted.first;
      local = target.globalToLocal(position);
    } else if (local!.dy >= target.size.height && low < mounted.length) {
      // 临时失效的回收行可能留下间隙，比较两侧后仍取最近的缓存行；
      // 不能假定行高固定或所有行都已排版。
      final next = mounted[low];
      final point = next.globalToLocal(position);
      if (-point.dy <= local.dy - target.size.height) {
        target = next;
        local = point;
      }
    }
    final layout = target.lineLayout;
    final point = local;
    final hit = layout.positionAt(Offset(point.dx, point.dy.clamp(0.0, math.max(0.0, layout.height - 0.01))));
    return TextPosition(offset: layout.start + hit.offset, affinity: hit.affinity);
  }

  int _lineCount;

  // 增删行后，编辑点以下的行号整体平移，各行显示的原文随之错位。
  // 把已排版的段落交给新位置上原文相同的行，只有内容真正改变的行重新排版。
  void _reuseShiftedLayouts() {
    final count = buffer.lineCount;
    if (count == _lineCount) return;
    _lineCount = count;
    if (_config.inlineRules.isNotEmpty) return;
    final pending = <RenderEditableLine>[];
    final donors = <String, List<RenderEditableLine>>{};
    for (final line in lines.values) {
      if (!line.laidOut || line.index >= count) continue;
      final text = line.lineLayout.text;
      final range = buffer.lineRange(line.index);
      if (range.end - range.start == text.length && buffer.getText(range.start, range.end) == text) continue;
      pending.add(line);
      (donors[text] ??= []).add(line);
    }
    if (pending.length < 2) return;
    final assigned = <RenderEditableLine, EditableLineLayout>{};
    final given = <RenderEditableLine>{};
    for (final line in pending) {
      final candidates = donors[buffer.lineText(line.index)];
      if (candidates == null || candidates.isEmpty) continue;
      final donor = candidates.removeLast();
      assigned[line] = donor.lineLayout;
      given.add(donor);
    }
    if (assigned.isEmpty) return;
    // 其余段落分给没有匹配到的行，这些行本来就要重新排版。
    final spare = [
      for (final line in pending)
        if (!given.contains(line)) line.lineLayout,
    ];
    for (final line in pending) {
      assigned[line] ??= spare.removeLast();
    }
    for (final MapEntry(key: line, value: layout) in assigned.entries) {
      if (!identical(line.lineLayout, layout)) line._adoptLayout(layout);
    }
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    buffer.removeListener(_reuseShiftedLayouts);
    _scratch.dispose();
    _probe.dispose();
    contentPadding.dispose();
    super.dispose();
  }
}

/// 行内容同步后需要的更新。
enum EditableLineChange {
  /// 排版与绘制都不受影响。
  none,

  /// 只有颜色等绘制属性变化，沿用原排版重绘。
  paint,

  /// 文字、组合范围或排版配置变化，需要重新排版。
  layout,
}

/// 一行文字的排版与几何查询，偏移均相对行首。
class EditableLineLayout {
  String _trailing = '';

  /// 排版正文，并为折行、光标命中和选区查询提供几何信息。
  final TextPainter painter = TextPainter();
  ({int from, int to, List<Rect> rects})? _boxCache;
  EditableInlineProjection? _inlineProjection;
  List<_InlineBox> _inlineBoxes = const [];

  /// 已排版的行内组件及其原文区间。
  EditableInlineProjection? get inlineProjection => _inlineProjection;

  /// 本行正文，不含换行符。
  String text = '';

  /// 行首在全文中的偏移。
  int start = 0;

  TextRange _composing = TextRange.empty;
  TextRange _selected = TextRange.empty;
  Color? _selectionTextColor;
  int _layoutRevision = -1;
  EditBuffer? _source;
  int _line = -1;
  int _docRevision = -1;
  int _spanRevision = -1;
  InlineSpan? _span;
  (double, int)? _rows;
  ({double inset, double extent})? _band;

  /// 单行定高时光标与选区带在行盒内的位置，见 [EditableScope.caretBand]。
  ({double inset, double extent})? get caretBand => _band;

  /// 读取本行当前内容，返回需要重新排版、只需重绘还是不受影响。
  EditableLineChange sync(EditableScope scope, int line) => _sync(scope, line, refreshSpan: true);

  EditableLineChange _sync(EditableScope scope, int line, {required bool refreshSpan}) {
    final buffer = scope.buffer;
    final config = scope.config;
    _trailing = scope.trailingText;
    var textChanged = false;
    // 同一编辑引擎的行号与修订号不变时正文和行首都不变，光标移动、闪烁等通知不必逐行截取比较。
    if (line != _line || buffer.docRevision != _docRevision || !identical(buffer, _source)) {
      // 行数减少后，回收槽位可能在重建前短暂指向已不存在的行，按文末空行处理。
      final range = line < buffer.lineCount ? buffer.lineRange(line) : TextRange.collapsed(buffer.length);
      final next = buffer.getText(range.start, range.end);
      textChanged = next != text;
      text = next;
      start = range.start;
      _source = buffer;
      _line = line;
      _docRevision = buffer.docRevision;
    }
    final range = TextRange(start: start, end: start + text.length);
    final composing = config.composingUnderline ? _local(buffer.composing, range) : TextRange.empty;
    final selected = config.selectionTextColor == null ? TextRange.empty : _local(scope.visibleSelection, range);
    final layoutChanged = _layoutRevision != scope.layoutRevision;
    if (layoutChanged) painter.markNeedsLayout();
    var change = textChanged || composing != _composing || layoutChanged
        ? EditableLineChange.layout
        : EditableLineChange.none;
    if (change == EditableLineChange.none && refreshSpan && _spanRevision != scope.spanRevision) {
      change = _refreshSpan(config, line);
    }
    // 选中字色覆盖层由排版器按文本、排版和字色自行作废。
    _composing = composing;
    _selected = selected;
    _selectionTextColor = config.selectionTextColor;
    _layoutRevision = scope.layoutRevision;
    // 需要重排时由排版重新装配，届时再记下装配版本。
    if (change != EditableLineChange.layout) _spanRevision = scope.spanRevision;
    return change;
  }

  // 重新装配本行并与上次排版的呈现比较；仅颜色不同时排版器只在绘制时重建段落。
  EditableLineChange _refreshSpan(EditableTextConfig config, int line) {
    if (_inlineProjection != null) return EditableLineChange.layout;
    final previous = _span;
    if (previous == null) return EditableLineChange.layout;
    final next = _appendTrailing(_buildSpan(config, line), config.style);
    switch (previous.compareTo(next)) {
      case RenderComparison.identical:
        return EditableLineChange.none;
      case RenderComparison.metadata:
        _span = next;
        painter.setText(next);
        return EditableLineChange.none;
      case RenderComparison.paint:
        _span = next;
        painter.setText(next);
        return EditableLineChange.paint;
      case RenderComparison.layout:
        return EditableLineChange.layout;
    }
  }

  /// 按给定宽度排版本行；[strut] 缺省取共享状态的实际行距。
  void perform(
    EditableScope scope,
    int line, {
    required double minWidth,
    required double maxWidth,
    StrutStyle? strut,
  }) => _perform(scope, line, minWidth: minWidth, maxWidth: maxWidth, strut: strut);

  void _perform(
    EditableScope scope,
    int line, {
    required double minWidth,
    required double maxWidth,
    StrutStyle? strut,
    _InlineContent? inlineContent,
    List<PlaceholderDimensions>? inlineDimensions,
  }) {
    _sync(scope, line, refreshSpan: false);
    final config = scope.config;
    final content =
        inlineContent != null &&
            inlineContent.text == text &&
            inlineContent.composing == _local(scope.buffer.composing, TextRange(start: start, end: start + text.length))
        ? inlineContent
        : null;
    final base = _buildSpan(config, line);
    final span = _span = _appendTrailing(content == null ? base : _withInlineChildren(base, content), config.style);
    _inlineProjection = content?.projection;
    _inlineBoxes = const [];
    _spanRevision = scope.spanRevision;
    final standard = strut ?? scope.strut;
    painter
      ..setText(span)
      ..textDirection = config.direction
      ..textAlign = config.align
      ..textScaler = config.scaler
      ..strutStyle = config.growLineForSpans ? scope._spanStrut(span, standard) : standard
      ..setPlaceholderDimensions(content == null ? null : inlineDimensions)
      ..layout(minWidth: math.min(minWidth, maxWidth), maxWidth: maxWidth);
    _band = strut == null ? scope.caretBand : null;
    _boxCache = null;
    // 强制行高下各视觉行等高：总高与排版配置都没变时视觉行数也没变，不必重新读取行度量。
    final rows = (painter.height, scope.layoutRevision);
    if (rows != _rows || config.growLineForSpans) {
      _rows = rows;
      rowHeight = painter.height / math.max(1, painter.computeLineMetrics().length);
    }
  }

  InlineSpan _appendTrailing(InlineSpan body, TextStyle style) => _trailing.isEmpty
      ? body
      : TextSpan(
          style: style,
          children: [
            body,
            TextSpan(text: _trailing),
          ],
        );

  int get _bodyLayoutEnd => _inlineProjection?.toLayout(text.length) ?? text.length;

  InlineSpan _buildSpan(EditableTextConfig config, int line) {
    final mask = config.obscuringCharacter;
    final builder = config.spanBuilder;
    final display = mask == null || (config.revealObscuredText && builder == null) ? text : mask * text.length;
    if (builder != null) {
      return builder(line: line, text: display, style: config.style, start: start, composing: _composing);
    }
    if (_composing.isCollapsed) return TextSpan(text: display, style: config.style);
    return TextSpan(
      style: config.style,
      children: [
        TextSpan(text: display.substring(0, _composing.start)),
        TextSpan(
          text: display.substring(_composing.start, _composing.end),
          style: const TextStyle(decoration: TextDecoration.underline),
        ),
        TextSpan(text: display.substring(_composing.end)),
      ],
    );
  }

  /// 正文和高亮都使用同一份选区字色覆盖层，保留原来的排版和 span；选区背景由行节点另行绘制。
  void paintText(Canvas canvas, Offset offset) {
    if (_selected.isCollapsed || _selectionTextColor == null) {
      painter.paint(canvas, offset);
      return;
    }
    painter.paintWithSelection(canvas, offset, [
      for (final rect in boxes(_selected.start, _selected.end)) rect.shift(offset),
    ], selectedTextColor: _selectionTextColor);
  }

  static TextRange _local(TextRange range, TextRange line) {
    if (!range.isValid || range.isCollapsed) return TextRange.empty;
    final start = math.max(range.start, line.start), end = math.min(range.end, line.end);
    return start < end ? TextRange(start: start - line.start, end: end - line.start) : TextRange.empty;
  }

  /// 排版高度。
  double get height => painter.height;

  /// 单个视觉行的高度。强制行高下各行等高，按排版结果均分，与排版器对行盒的取整保持一致。
  double rowHeight = 0;

  /// 行内偏移处的光标矩形：高度取视觉行盒，单行定高时取基准行高并贴合基线。
  Rect caretRect(int offset, TextAffinity affinity, double width) {
    final afterTrailing = offset == text.length && _trailing.isNotEmpty && affinity == TextAffinity.upstream;
    final position = afterTrailing
        ? TextPosition(offset: _bodyLayoutEnd + _trailing.length, affinity: affinity)
        : _layoutPosition(TextPosition(offset: offset.clamp(0, text.length), affinity: affinity));
    final origin =
        (afterTrailing ? null : _inlineCaret(offset, affinity, width)) ??
        painter.getOffsetForCaret(position, Rect.fromLTWH(0, 0, width, rowHeight));
    final band = _band;
    if (band == null) return Rect.fromLTWH(origin.dx, origin.dy, width, rowHeight);
    return Rect.fromLTWH(origin.dx, origin.dy + band.inset, width, band.extent);
  }

  /// 把字框的上下沿贴合所在视觉行的行盒，单行定高时贴合光标带；[bottom] 限制行盒下沿。
  Rect alignRow(Rect rect, {double? bottom}) {
    final height = rowHeight;
    if (height <= 0) return rect;
    final top = (rect.center.dy / height).floor() * height;
    final band = _band;
    if (band != null) return Rect.fromLTWH(rect.left, top + band.inset, rect.width, band.extent);
    return Rect.fromLTRB(rect.left, math.max(0.0, top), rect.right, math.min(bottom ?? painter.height, top + height));
  }

  /// 行内范围覆盖的矩形，每个视觉行一段。
  List<Rect> boxes(int from, int to) {
    final cached = _boxCache;
    if (cached != null && cached.from == from && cached.to == to) return cached.rects;
    // 连续色带、选中文字覆盖层、工具条锚点共用同一份排版字框。
    final projection = _inlineProjection;
    final rects = List<Rect>.unmodifiable([
      for (final box in painter.getBoxesForSelection(
        TextSelection(
          baseOffset: projection?.toLayout(from, affinity: TextAffinity.upstream) ?? from,
          extentOffset: projection?.toLayout(to) ?? to,
        ),
        boxHeightStyle: BoxHeightStyle.max,
      ))
        box.toRect(),
    ]);
    _boxCache = (from: from, to: to, rects: rects);
    return rects;
  }

  /// 行内坐标命中的文本位置。
  TextPosition positionAt(Offset local) {
    for (final box in _inlineBoxes) {
      if (!box.rect.contains(local)) continue;
      final leading = (local.dx < box.rect.center.dx) == (box.direction == TextDirection.ltr);
      return TextPosition(
        offset: leading ? box.range.start : box.range.end,
        affinity: leading ? TextAffinity.downstream : TextAffinity.upstream,
      );
    }
    final hit = painter.getPositionForOffset(local);
    if (_trailing.isNotEmpty && hit.offset >= _bodyLayoutEnd) {
      final near = caretRect(text.length, TextAffinity.downstream, 0).left;
      final far = caretRect(text.length, TextAffinity.upstream, 0).left;
      return TextPosition(
        offset: text.length,
        affinity: (local.dx - far).abs() < (local.dx - near).abs() ? TextAffinity.upstream : TextAffinity.downstream,
      );
    }
    final projection = _inlineProjection;
    final position = projection == null
        ? hit
        : TextPosition(offset: projection.toSource(hit.offset), affinity: hit.affinity);
    return position.offset > text.length ? TextPosition(offset: text.length) : position;
  }

  /// 光标所在的词范围；掩码文字不暴露词边界。
  TextRange wordAt(TextPosition position, {required bool obscured}) => obscured
      ? TextRange(start: 0, end: text.length)
      : _sourceRange(painter.getWordBoundary(_layoutPosition(position)));

  /// 光标所在视觉行的范围。
  TextRange visualLineAt(TextPosition position) => _sourceRange(painter.getLineBoundary(_layoutPosition(position)));

  TextPosition _layoutPosition(TextPosition position) {
    final projection = _inlineProjection;
    if (projection == null) return position;
    return TextPosition(
      offset: projection.toLayout(position.offset, affinity: position.affinity),
      affinity: position.affinity,
    );
  }

  TextRange _sourceRange(TextRange range) {
    if (_trailing.isNotEmpty && range.isValid) {
      range = TextRange(start: range.start.clamp(0, _bodyLayoutEnd), end: range.end.clamp(0, _bodyLayoutEnd));
    }
    final projection = _inlineProjection;
    return projection == null || !range.isValid
        ? range
        : TextRange(start: projection.toSource(range.start), end: projection.toSource(range.end));
  }

  Offset? _inlineCaret(int offset, TextAffinity affinity, double width) {
    for (final box in _inlineBoxes) {
      final range = box.range;
      if (offset < range.start || offset > range.end) continue;
      final leading = offset == range.start
          ? (affinity == TextAffinity.downstream || offset == 0 ? true : null)
          : offset == range.end
          ? (affinity == TextAffinity.upstream || offset == text.length ? false : null)
          : affinity == TextAffinity.upstream;
      if (leading == null) continue;
      final ltr = box.direction == TextDirection.ltr;
      final x = leading == ltr ? box.rect.left : box.rect.right;
      return Offset(ltr ? x : math.max(0, x - width), box.rowTop);
    }
    return null;
  }

  /// 在本行内上下移动一个视觉行，越出本行时返回 null。
  TextPosition? vertical(TextPosition position, {required bool down, required double x}) {
    // 按行盒步进：单行定高时光标比行盒矮，不能用光标高度推算相邻视觉行。
    final top = caretRect(position.offset, position.affinity, 0).top - (_band?.inset ?? 0);
    final y = down ? top + rowHeight * 1.5 : top - rowHeight / 2;
    if (y < 0 || y >= painter.height) return null;
    return positionAt(Offset(x, y));
  }

  /// 从相邻行进入本行时，首个或末个视觉行上最接近 [x] 的位置。
  TextPosition edge({required bool top, required double x}) {
    final half = rowHeight / 2;
    return positionAt(Offset(x, top ? half : math.max(half, painter.height - half)));
  }

  /// 释放排版器，覆盖层随之释放。
  void dispose() {
    painter.dispose();
  }
}

/// 一个逻辑行的叶子节点，由回收列表按可见范围挂载。
class EditableLine extends LeafRenderObjectWidget {
  /// 创建行节点。
  const EditableLine({super.key, required this.scope, required this.index});

  /// 共享状态。
  final EditableScope scope;

  /// 逻辑行号。
  final int index;

  @override
  RenderEditableLine createRenderObject(BuildContext context) => RenderEditableLine(scope, index);

  @override
  void updateRenderObject(BuildContext context, RenderEditableLine renderObject) {
    renderObject
      ..scope = scope
      ..index = index;
  }
}

/// 排版并绘制一行文字；选区色带与光标由编辑器统一绘制。
class RenderEditableLine extends RenderBox {
  /// 创建行渲染对象。
  RenderEditableLine(this._scope, this._index);

  /// 本行排版；增删行后可能换成原先排版过相同原文的段落。
  EditableLineLayout get lineLayout => _lineLayout;
  EditableLineLayout _lineLayout = EditableLineLayout();

  void _adoptLayout(EditableLineLayout layout) {
    _lineLayout = layout;
    // 段落原文与宽度不变时，重新排版只校对行首与样式，不重排文字。
    markNeedsLayout();
  }

  /// 不受宽度约束时的文字宽度，含光标余量。
  double naturalWidth = 0;

  Object? _painted;
  bool _stale = true;
  final _startLeader = LayerHandle<LeaderLayer>(), _endLeader = LayerHandle<LeaderLayer>();

  /// 排版是否与当前文字一致；修改后到下一帧排版前，几何查询改用临时测量。
  bool get laidOut => !_stale && hasSize;

  /// 行已排版且位于回收列表的有效窗口，坐标可用于命中与显露。
  bool get hasViewportOffset {
    if (!attached || !laidOut) return false;
    RenderObject child = this;
    for (var parent = child.parent; parent != null; parent = parent.parent) {
      // 停放的行仍挂载，但列表不会为它提供滚动偏移。
      if (parent is RenderVirtualItems) return parent.childScrollOffset(child) != null;
      child = parent;
    }
    return true;
  }

  @override
  void markNeedsLayout() {
    _stale = true;
    super.markNeedsLayout();
  }

  /// 共享状态。
  EditableScope get scope => _scope;
  EditableScope _scope;
  set scope(EditableScope value) {
    if (identical(value, _scope)) return;
    if (attached) _unbind();
    _scope = value;
    if (attached) _bind();
    markNeedsLayout();
  }

  /// 逻辑行号。
  int get index => _index;
  int _index;
  set index(int value) {
    if (value == _index) return;
    if (attached && identical(_scope.lines[_index], this)) _scope.lines.remove(_index);
    _index = value;
    if (attached) _scope.lines[value] = this;
    markNeedsLayout();
  }

  void _bind() {
    _scope
      ..addListener(_handleChanged)
      ..lines[_index] = this;
    _scope.buffer.addListener(_handleChanged);
  }

  void _unbind() {
    _scope.removeListener(_handleChanged);
    _scope.buffer.removeListener(_handleChanged);
    if (identical(_scope.lines[_index], this)) _scope.lines.remove(_index);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _bind();
    _scope.markLinesChanged();
  }

  @override
  void detach() {
    _unbind();
    _scope.markLinesChanged();
    super.detach();
  }

  @override
  void dispose() {
    _startLeader.layer = null;
    _endLeader.layer = null;
    lineLayout.dispose();
    super.dispose();
  }

  // 文字变化才重排，高亮颜色变化只重绘；选区只在落到本行的部分变化时重绘。
  void _handleChanged() {
    if (_index >= _scope.buffer.lineCount) return;
    switch (lineLayout.sync(_scope, _index)) {
      case EditableLineChange.layout:
        markNeedsLayout();
      case EditableLineChange.paint:
        markNeedsPaint();
      case EditableLineChange.none:
        if (_paintState() != _painted) markNeedsPaint();
    }
  }

  Object _paintState() {
    final selection = _scope.buffer.selection;
    final start = lineLayout.start, end = start + lineLayout.text.length;
    final config = _scope.config;
    // 底色由编辑器绘制，句柄只影响自身端点所在行。
    (LayerLink, int)? leader(LayerLink? link, int offset) =>
        link != null && offset >= start && offset <= end ? (link, offset - start) : null;
    final startLeader = leader(_scope.startHandleLink, selection.start);
    final endLeader = leader(_scope.endHandleLink, selection.end);
    return (
      lineLayout._selected,
      lineLayout._selected.isCollapsed ? null : config.selectionTextColor,
      startLeader,
      endLeader,
      selection.isCollapsed && (startLeader != null || endLeader != null) ? selection.affinity : null,
    );
  }

  // 端点落在本行时挂出句柄锚点，位置取端点光标的底部；不在本行则撤下。
  void _paintLeader(
    PaintingContext context,
    LayerHandle<LeaderLayer> handle,
    LayerLink? link,
    int at,
    TextAffinity affinity,
    Offset offset,
  ) {
    final local = at - lineLayout.start;
    if (link == null || local < 0 || local > lineLayout.text.length) {
      handle.layer = null;
      return;
    }
    // 光标水滴对齐实际绘制矩形的中心，不能以零宽文字边界代替（RTL 也受光标宽度影响）。
    final collapsed = _scope.buffer.selection.isCollapsed;
    final caret = lineLayout.caretRect(local, affinity, collapsed ? _scope.config.caretWidth : 0);
    final anchor = (collapsed ? caret.bottomCenter : caret.bottomLeft) + offset;
    context.pushLayer(handle.layer = LeaderLayer(link: link, offset: anchor), (_, _) {}, Offset.zero);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void performLayout() => _layoutLine();

  void _layoutLine({_InlineContent? inlineContent, List<PlaceholderDimensions>? inlineDimensions}) {
    final config = _scope.config;
    final caret = config.caretWidth;
    // 不换行时虚拟列表以视口宽度为下限。短行仍按视口对齐，长行用自然宽度上报行程。
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth;
    final available = math.max(0.0, width - caret);
    lineLayout._perform(
      _scope,
      _index,
      minWidth: available,
      maxWidth: config.softWrap ? available : double.infinity,
      inlineContent: inlineContent,
      inlineDimensions: inlineDimensions,
    );
    _scope.wrapWidth = available;
    naturalWidth = lineLayout.painter.maxIntrinsicWidth.ceilToDouble() + caret;
    size = constraints.constrain(
      .new(config.softWrap ? lineLayout.painter.width + caret : naturalWidth, lineLayout.height),
    );
    _positionInlineChildren();
    _stale = false;
    _scope.markLinesChanged();
  }

  void _positionInlineChildren() {}

  /// 文本选区落在本行的连续色带，行内坐标。
  ///
  /// 缺省按视觉行取选中文字范围；选中的换行符保留一个空格宽的标记。
  /// 启用行尾延伸后，完整行返回整个行盒，换行符从文字末尾补到行盒边缘。
  ({bool fillsLine, List<Rect> rects})? selectionBands(TextRange selection, {Rect? clip}) {
    if (!laidOut || !selection.isValid || selection.isCollapsed) return null;
    final layout = lineLayout;
    final start = layout.start, length = layout.text.length;
    final extend = _scope.config.selectionExtendToLineEnd;
    // 跨行范围到达空行时补充整行终点反馈，不扩展真实选区或复制内容。
    if (length == 0 && selection.start < start && selection.end == start) {
      return (fillsLine: extend, rects: [extend ? _lineBox : _newlineBox(0)]);
    }
    if (selection.end <= start || selection.start > start + length) return null;
    final newline = selection.end > start + length;
    if (extend && newline && selection.start <= start) return (fillsLine: true, rects: [_lineBox]);
    var from = (selection.start - start).clamp(0, length), to = (selection.end - start).clamp(0, length);
    // 长逻辑行可能折成大量视觉行，只查询视口相交的视觉行，避免全选时生成屏外字框。
    if (clip != null && _scope.config.softWrap && clip.height < size.height) {
      final first = layout.visualLineAt(layout.positionAt(Offset(0, math.max(0, clip.top))));
      final last = layout.visualLineAt(layout.positionAt(Offset(0, math.max(0, clip.bottom - 1e-3))));
      from = math.max(from, first.start);
      to = math.min(to, last.end);
    }
    final rects = <Rect>[
      if (to > from)
        for (final rect in layout.boxes(from, to)) _alignSelectionRow(rect),
    ];
    if (newline && extend) {
      final tail = layout.caretRect(length, TextAffinity.upstream, 0);
      rects.add(
        _alignSelectionRow(
          _scope.config.direction == .rtl
              ? .fromLTRB(_lineBox.left, tail.top, tail.left, tail.bottom)
              : .fromLTRB(tail.left, tail.top, _lineBox.right, tail.bottom),
        ),
      );
    } else if (newline) {
      rects.add(_newlineBox(length));
    }
    return rects.isEmpty ? null : (fillsLine: false, rects: rects);
  }

  // 字框的上下沿跟随字体度量，统一贴合固定视觉行盒后才与相邻行严密相接。
  Rect _alignSelectionRow(Rect rect) => lineLayout.alignRow(rect, bottom: size.height);

  // 换行占一个空格的可见宽度，视觉反馈不扩大真实选区，也不会复制额外空格。
  Rect _newlineBox(int offset) =>
      _alignSelectionRow(lineLayout.caretRect(offset, TextAffinity.downstream, _scope.selectionBreakWidth));

  // 横向溢出时短行的布局宽度不再包含最长行留出的空白，整行色带仍要覆盖这段空白。
  Rect get _lineBox {
    final band = lineLayout.caretBand;
    if (band != null) return .fromLTWH(0, band.inset, size.width, band.extent);
    if (!_scope.config.softWrap) {
      for (var node = parent; node != null; node = node.parent) {
        if (node is! RenderVirtualItems) continue;
        // 虚拟段尺寸含左右留白，色带与行对齐使用同一份最长行净宽。
        final width = node.size.width - node.insets.horizontal;
        if (width > size.width) {
          return .fromLTWH((size.width - width) * _scope.config.lineAnchor, 0, width, size.height);
        }
        break;
      }
    }
    return Offset.zero & size;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _painted = _paintState();
    final selection = _scope.buffer.selection;
    lineLayout.paintText(context.canvas, offset);
    // 起点取下游、终点取上游，折行处的终点句柄留在上一视觉行末尾。
    final collapsed = selection.isCollapsed;
    _paintLeader(
      context,
      _startLeader,
      _scope.startHandleLink,
      selection.start,
      collapsed ? selection.affinity : TextAffinity.downstream,
      offset,
    );
    _paintLeader(
      context,
      _endLeader,
      _scope.endHandleLink,
      selection.end,
      collapsed ? selection.affinity : _scope.rangeEndAffinity(selection.end),
      offset,
    );
  }
}
