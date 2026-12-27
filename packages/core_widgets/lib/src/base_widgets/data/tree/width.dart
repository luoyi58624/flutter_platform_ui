import 'dart:math' as math;
import 'dart:typed_data';

import 'package:core_widgets/cores.dart' show ScrollHostPosition;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart';

/// 只测量实际挂载的行，已滚出视口的宽度仍保留，避免横向滚动范围来回跳变。
class TreeWidths extends ChangeNotifier {
  // 宽度与定位前缀各一个 double。按可见槽位分块，跳到十万行以后也只为到过的窗口分配。
  var _pages = <int, _MeasurePage>{};
  double _peak = 0;
  ({int index, double start, ScrollHostPosition position})? _pending;

  /// 仅计实际分配的数值页，不含 Dart 对象头和页索引。
  @visibleForTesting
  int get debugStorageBytes => _pages.length * _MeasurePage.size * 2 * Float64List.bytesPerElement;

  double? _end(int index) {
    final page = _pages[index ~/ _MeasurePage.size];
    if (page == null) return null;
    final end = page.data[(index % _MeasurePage.size) * 2 + 1];
    return end < 0 ? null : end;
  }

  /// 双轴视口在行布局前后各取一次宽度。新挂载的目标此时已有真实前缀，
  /// 在视口提交横轴范围前同步修正位置，避免第一帧只画出缩进。
  double contentWidth(double viewportWidth) {
    final width = math.max(viewportWidth, _peak);
    final request = _pending;
    if (request != null) {
      final end = _end(request.index);
      if (end != null) {
        _pending = null;
        final position = request.position;
        final offset = _offset(position.pixels, request.start, end, viewportWidth, width - viewportWidth);
        if (offset != position.pixels) position.correctBy(offset - position.pixels);
      }
    }
    return width;
  }

  void cancelReveal() => _pending = null;

  /// [revealEnd] 是从阅读起点到首段标签的距离，不包括自然排版的长文件名后半段。
  void report(int index, double width, double revealEnd) {
    final before = _peak;
    _write(index, width, revealEnd);
    if (before != _peak) notifyListeners();
  }

  void _write(int index, double width, double revealEnd) {
    final page = _pages[index ~/ _MeasurePage.size] ??= _MeasurePage();
    final slot = (index % _MeasurePage.size) * 2;
    final old = page.data[slot];
    page.data[slot + 1] = revealEnd;
    if (old == width) return;
    page.data[slot] = width;
    if (width >= page.peak) {
      page.peak = width;
      if (width > _peak) _peak = width;
    } else if (old == page.peak) {
      // 只有原先的最宽行变窄，才在本页重找最大值；跨页只检查各页的峰值。
      page.shrink();
      if (old == _peak && page.peak < old) {
        _peak = 0;
        for (final candidate in _pages.values) {
          if (candidate.peak > _peak) _peak = candidate.peak;
          if (_peak == old) break;
        }
      }
    }
  }

  /// 已测行可以在键盘事件中直接定位；未测行交给本次纵向布局，不估算图标或自定义前缀。
  void reveal(int index, double start, ScrollHostPosition position, {bool defer = false}) {
    _pending = null;
    if (!position.hasDimensions) return;
    final end = _end(index);
    if (end == null) {
      if (defer) _pending = (index: index, start: start, position: position);
      return;
    }
    final offset = _offset(position.pixels, start, end, position.viewportDimension, position.maxScrollExtent);
    if (offset != position.pixels) position.jumpTo(offset);
  }

  // 如果连前缀都放不下，优先让用户看见标签开头。
  static double _offset(double pixels, double start, double end, double viewport, double max) {
    final min = end - viewport;
    return pixels.clamp(min, math.max(min, start)).clamp(0.0, max).toDouble();
  }

  /// 单分支开合只平移变更点之后的槽位；跨多次变更时按业务键回查。
  void remap(int? Function(int) indexOf, {({int start, int delta})? shift}) {
    cancelReveal();
    if (_pages.isEmpty) return;
    final before = _peak;
    final previous = _pages;
    _pages = {};
    _peak = 0;
    const size = _MeasurePage.size;
    final start = shift?.start ?? 0;
    final delta = shift?.delta ?? 0;
    final resume = start + math.max(0, -delta);
    for (final entry in previous.entries) {
      final base = entry.key * size;
      if (shift != null) {
        if (base >= start && base + size <= resume) continue;
        // 变更点之前和整页平移的测量页只改页号；横向峰值仍按剩余页重新汇总。
        if (base + size <= start || (base >= resume && delta % size == 0)) {
          _pages[base < start ? entry.key : (base + delta) ~/ size] = entry.value;
          if (entry.value.peak > _peak) _peak = entry.value.peak;
          continue;
        }
      }
      final data = entry.value.data;
      for (var i = 0; i < data.length; i += 2) {
        if (data[i] < 0) continue;
        final from = base + i ~/ 2;
        if (from >= start && from < resume) continue;
        final index = shift == null ? indexOf(from) : (from < start ? from : from + delta);
        if (index != null) _write(index, data[i], data[i + 1]);
      }
    }
    if (before != _peak) notifyListeners();
  }

  void clear() {
    cancelReveal();
    if (_pages.isEmpty) return;
    _pages.clear();
    _peak = 0;
    notifyListeners();
  }
}

class _MeasurePage {
  static const size = 64;
  // -1 标记未挂载；零宽、零前缀都是合法测量结果。
  final data = Float64List(size * 2)..fillRange(0, size * 2, -1);
  double peak = 0;

  void shrink() {
    peak = 0;
    for (var i = 0; i < data.length; i += 2) {
      if (data[i] > peak) peak = data[i];
    }
  }
}

/// 截断策略由当前视口共享，避免把横向滚动后的内容宽度误当成窗口宽度。
typedef TreeLabelFit = ({double width, double reserve});

/// 行内容：起始侧是缩进后的前缀（展开控件与图标），随后是标签，排版结果回报给双轴视口。
///
/// 默认标签按自然宽度排版，横向范围随最宽的行增长。[labelFit] 非空时标签限制在行的剩余宽度内，
/// 由标签自身的溢出样式截断，只回报前缀加一小段标签，前缀放不下时才产生横向范围。
class TreeRow extends MultiChildRenderObjectWidget {
  TreeRow({
    super.key,
    required this.widths,
    required this.index,
    required this.padding,
    required this.labelFit,
    required this.textDirection,
    required Widget lead,
    required Widget label,
  }) : super(children: [lead, label]);

  final TreeWidths widths;
  final int index;

  /// 已叠加层级缩进并按阅读方向解析的内边距。
  final EdgeInsets padding;

  /// 截断所依据的窗口宽度，不是为其他深层路径加宽后的整行宽度。null 表示自然排版。
  final TreeLabelFit? labelFit;
  final TextDirection textDirection;

  @override
  RenderTreeRow createRenderObject(BuildContext context) =>
      RenderTreeRow(widths: widths, index: index, padding: padding, labelFit: labelFit, textDirection: textDirection);

  @override
  void updateRenderObject(BuildContext context, RenderTreeRow renderObject) {
    renderObject.configure(
      widths: widths,
      index: index,
      padding: padding,
      labelFit: labelFit,
      textDirection: textDirection,
    );
  }
}

class _TreeRowParentData extends ContainerBoxParentData<RenderBox> {}

typedef _RowLayout = ({Size size, Size lead, Size label, double reported});

/// 前缀按自然宽度排在起始侧，标签紧随其后；两者在行高内垂直居中。
class RenderTreeRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TreeRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TreeRowParentData> {
  RenderTreeRow({
    required this._widths,
    required this._index,
    required this._padding,
    required this._labelFit,
    required this._textDirection,
  });

  TreeWidths _widths;
  int _index;
  EdgeInsets _padding;
  TreeLabelFit? _labelFit;
  TextDirection _textDirection;

  void configure({
    required TreeWidths widths,
    required int index,
    required EdgeInsets padding,
    required TreeLabelFit? labelFit,
    required TextDirection textDirection,
  }) {
    if (_widths == widths &&
        _index == index &&
        _padding == padding &&
        _labelFit == labelFit &&
        _textDirection == textDirection &&
        widths._end(index) != null) {
      return;
    }
    _widths = widths;
    _index = index;
    _padding = padding;
    _labelFit = labelFit;
    _textDirection = textDirection;
    // 结构投影变化后即使内容相同，也需要向新的宽度缓存登记。
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TreeRowParentData) child.parentData = _TreeRowParentData();
  }

  _RowLayout _compute(BoxConstraints constraints, ChildLayouter layoutChild) {
    final inner = BoxConstraints(maxHeight: math.max(0.0, constraints.maxHeight - _padding.vertical));
    final lead = layoutChild(firstChild!, inner);
    final fixed = _padding.horizontal + lead.width;
    final fit = constraints.hasBoundedWidth ? _labelFit : null;
    final label = layoutChild(
      lastChild!,
      fit != null
          ? inner.copyWith(maxWidth: math.max(math.min(fit.width, constraints.maxWidth) - fixed, fit.reserve))
          : inner,
    );
    final natural = fixed + label.width;
    return (
      size: constraints.constrain(Size(natural, math.max(lead.height, label.height) + _padding.vertical)),
      lead: lead,
      label: label,
      // 只回报前缀和实际保留的标签，不把当前视口宽度写进缓存。
      reported: fit != null ? fixed + math.min(label.width, fit.reserve) : natural,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _compute(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final layout = _compute(constraints, ChildLayoutHelper.layoutChild);
    size = layout.size;
    final inner = size.height - _padding.vertical;
    double top(Size child) => _padding.top + (inner - child.height) / 2;
    final ltr = _textDirection == TextDirection.ltr;
    final leadX = ltr ? _padding.left : size.width - _padding.right - layout.lead.width;
    final labelX = ltr ? leadX + layout.lead.width : leadX - layout.label.width;
    (firstChild!.parentData! as _TreeRowParentData).offset = Offset(leadX, top(layout.lead));
    (lastChild!.parentData! as _TreeRowParentData).offset = Offset(labelX, top(layout.label));
    // 自然排版保留完整可滚动范围，键盘只需要露出文件名开头。
    final end = _labelFit != null
        ? layout.reported
        : math.min(layout.reported, _padding.horizontal + layout.lead.width + 48.0);
    _widths.report(_index, layout.reported, end);
  }

  // 两个子节点横向并排，宽度相加、高度取大；标签不折行，最小宽度与自然宽度相同。
  @override
  double computeMinIntrinsicWidth(double height) => computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _padding.horizontal + firstChild!.getMaxIntrinsicWidth(height) + lastChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _padding.vertical +
      math.max(firstChild!.getMinIntrinsicHeight(double.infinity), lastChild!.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _padding.vertical +
      math.max(firstChild!.getMaxIntrinsicHeight(double.infinity), lastChild!.getMaxIntrinsicHeight(double.infinity));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
