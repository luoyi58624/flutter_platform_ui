import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show FlutterErrorDetails, ValueListenable;
import 'package:flutter/gestures.dart' show HitTestTarget;
import 'package:flutter/painting.dart' as flutter show TextPainter;
import 'package:flutter/rendering.dart' hide TextPainter;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show CharacterBoundary;

import '../../../../flutter_widgets.dart' show IconData, Widget, WidgetSpan;
import '../../selection/core/participant.dart';
import '../../../foundation/benchmark_probe.dart';
import '../render/content.dart';
import '../render/render.dart' show RenderDiv, RenderDivBinding;
import '../style/engin/bit_mask.dart';
import '../style/engin/field_spec.dart';
import '../../../styles/style/resolved.dart';
import 'icon_span.dart' show FontIconSpan;
import 'inline.dart' show InlineSpanProvider, SelfScaledWidgetSpan;
import 'painter.dart';
import 'style_adapter.dart';

export 'style_adapter.dart' show TextStyleAdapter;

part 'content.dart';
part 'layout.dart';
part 'resolver.dart';
part 'selection.dart';

/// RenderDiv 的文字内容。首次显示依次经过构造、[layout]、[finishLayout] 和 [paint]。
///
/// [setPayload] 换正文，[styleCommit] 接收样式变化。段落交给 TextPainter，
/// 只有带 WidgetSpan 的内容才测量子项，选区按需交给独立的 [selectionContent]。
class TextEngine implements DivContent, LazySelectionParticipantHost {
  /// 宿主终身固定；只在声明了外部解析器时为普通字符串解析显示值。
  TextEngine(RenderDiv host, [Object? value]) : _host = host {
    assert(++BenchmarkProbe.textLayerInstantiateCount > 0);
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
    try {
      if (value is String && _TextResolution.current == null) {
        _source = _plain = value;
        if (host.attached) {
          syncSelectionParticipation();
          selectionParticipant?.notifySelectionContentChanged();
        }
      } else if (value != null) {
        setPayload(value);
      }
    } catch (_) {
      dispose();
      rethrow;
    }
  }

  RenderDiv? _host;
  Object? _source;
  String _plain = '';
  TextContent? _content;
  _TextBinding? _binding;
  TextEnvironment? _environment;
  TextPaintInput? _input;
  TextPainter? _primary;
  // 首次排版之前也允许试算。试算借用独立副本，不得改写主段落。
  TextPainter get _painter => _primary ??= .new();
  bool get _hasLayout => _primary?.hasLayout ?? false;
  int? _configuredAlpha;
  double? Function(TextStyle)? _configuredWeight;
  Size _size = .zero;
  Offset _alignment = .zero;
  ui.Shader? overflowShader;
  bool _lastHitIncludedTextContent = false;
  _TextSelectionAdapter? _selectionOrNull;
  _TextSelectionAdapter get _selection => _selectionOrNull ??= .new(this);

  @override
  Object? get payload => _source;

  /// 字体图标仍按字形排版，但不继承正文的缩放与字重策略。
  bool get isIcon => _source is IconData;

  /// Element 只需占位项，不应因此创建普通文字的原始片段树。
  List<WidgetSpan> get widgetSpans => _content?.spans ?? const [];
  bool get _hasInline => _content?.spans.isNotEmpty ?? false;

  /// 纯字符串在显式读取结构或命中片段时才需要原始树。
  TextContent get structure => _content ??= .parse(_plain);

  /// RenderDiv 给出内容区约束。试算不影响已排好的段落和行内子项。
  @override
  Size layout(
    BoxConstraints constraints,
    Offset origin, {
    required ResolvedStyle style,
    bool fillWidth = false,
    bool dry = false,
  }) {
    final input = _paintInput(style: style, origin: origin);
    return dry
        ? computeDryMetrics(constraints, input, fillWidth: fillWidth).size
        : layoutContent(constraints, input, fillWidth: fillWidth);
  }

  /// 真实排版：普通文字只需配置并布局一次，混排才读写占位几何。
  Size layoutContent(BoxConstraints constraints, TextPaintInput input, {bool fillWidth = false}) {
    _updatePainter(input);
    final painter = _primary!;
    final inline = _hasInline ? _content : null;
    if (inline != null) painter.setPlaceholderDimensions(inline._measure(_host!, painter, constraints, dry: false));
    final tight = fillWidth && input.style.box.alignment == null && constraints.hasBoundedWidth;
    painter.layout(minWidth: tight ? constraints.maxWidth : 0, maxWidth: _maxWidth(input, constraints.maxWidth));
    _input = input;
    final measured = isIcon ? Size.square(_iconExtent(input)) : painter.size;
    _size = measured.width <= constraints.maxWidth && measured.height <= constraints.maxHeight
        ? measured
        : constraints.loosen().constrain(measured);
    _selectionOrNull?.clearPaintCache();
    inline?._position(_host!, painter.inlinePlaceholderBoxes ?? const []);
    _updateFade(input);
    return _size;
  }

  @override
  void finishLayout(Size contentSize) {
    // 同一轮真实排版已经保存了内容原点、环境和最终样式，不再组装一次输入。
    final input = _input!;
    _alignment =
        input.style.box.alignment
            ?.resolve(input.textDirection)
            .alongOffset(.new(contentSize.width - _size.width, contentSize.height - _size.height)) ??
        .zero;
    selectionParticipant?.notifySelectionGeometryChanged();
  }

  /// 复用本轮布局输入。只有手工盒或样式变化才重新取值，失效的段落由 _refresh 校准。
  @override
  void paint(PaintingContext context, Offset offset) {
    final layout = _input;
    final reuse =
        layout != null && _environment != null && _hasLayout && identical(layout.style, _host!.committedResolvedStyle);
    final input = reuse ? layout : _paintInput();
    _refresh(input);
    final canvas = context.canvas;
    final local = textPaintOrigin;
    final origin = local == .zero ? offset : offset + local;
    final clip = overflowNeedsClipping;
    if (clip) _beginClip(canvas, origin);
    final mirror = isIcon && (_source as IconData).matchTextDirection && input.textDirection == .rtl;
    if (mirror) {
      canvas.save();
      canvas.translate(origin.dx * 2 + _painter.width, 0);
      canvas.scale(-1, 1);
    }
    final selection = selectionParticipant?.currentSelectionRange;
    if (selection == null) {
      _painter.paint(canvas, origin);
    } else {
      _selection.paintText(canvas, offset, selection);
    }
    if (mirror) canvas.restore();
    if (_hasInline) _content!._paint(_host!, context, origin);
    if (clip) _endClip(canvas, origin);
  }

  /// 段落几何发生变化才要求盒子重排，单纯换色只使绘制配置失效。
  @override
  void styleCommit(ResolvedStyle previous, ResolvedStyle current, FieldMask changedMask) {
    final directionChanged = previous.inheritedBox.direction != current.inheritedBox.direction;
    if (directionChanged ||
        previous.textOptions != current.textOptions ||
        FieldMask.and(changedMask, textLayoutAffectingMask).isNotEmpty) {
      _invalidateLayout();
      _host!.markNeedsLayout();
    } else if (FieldMask.and(changedMask, textGroupMask).isNotEmpty) {
      _invalidatePaint();
    }
    if (directionChanged) _host!.markNeedsSemanticsUpdate();
  }

  @override
  void attach() {
    syncSelectionParticipation();
    _refreshResolution();
  }

  @override
  void detach() {
    _unbindText();
    syncSelectionParticipation();
  }

  /// 卸载时归还选区、字体监听和排版器；覆盖层与测量副本随排版器释放。
  @override
  void dispose() {
    _unbindText();
    _selectionOrNull?.dispose();
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _primary?.dispose();
    _host = null;
  }

  // 正文与环境更新

  @override
  bool tryUpdatePayload(Object? value) {
    if (value == null ||
        value is Widget ||
        value is Iterable ||
        value is InlineSpan ||
        widgetSpans.isNotEmpty ||
        isIcon != (value is IconData)) {
      return false;
    }
    setPayload(value);
    return true;
  }

  /// 等价内容保留缓存；非空换字沿用已解析样式，下一次布局仍校验新环境。
  @override
  void setPayload(Object? value) {
    if (value is Widget || value is RenderObject) {
      throw FlutterError('文本内核只接收自绘载荷，Widget 子树应由 Element 管理。');
    }
    if (value is Iterable) value = value.where((item) => item != null).toList(growable: false);
    if (identical(_source, value)) return;
    final contentEquivalent = _samePayload(_source, value);
    TextContent? content;
    if (_host?.managesSlots != true && value is! String) {
      // 只解析一次：校验和显示使用同一批占位，发布模式同样不能静默丢掉 Widget。
      content = .parse(value);
      if (content.spans.isNotEmpty) {
        throw FlutterError('RenderDiv 无 Element，不能接收需要挂载 WidgetSpan 的混排内容。');
      }
    }
    final previous = _source;
    final wasPlain = _plainText;
    _source = value;
    if (contentEquivalent) return;
    if (wasPlain != _plainText && _host?.committedResolvedStyle.box.opacity != null) {
      _host!.markNeedsCompositingBitsUpdate();
    }
    final display = _binding == null && _TextResolution.current == null ? null : _resolveText(previous: previous);
    _commitDisplay(previous, display, content: content);
  }

  /// 富文本按值比较：Text 等每次构建都新建 TextSpan，等值重建不能当成换内容而重新排版、打断拖选。
  /// TextSpan.== 未比较 locale 和 spellOut，后者还影响外部解析资格。
  static bool _samePayload(Object? first, Object? second) {
    if (first is TextSpan &&
        second is TextSpan &&
        (first.locale != second.locale || first.spellOut != second.spellOut)) {
      return false;
    }
    if (first is Iterable && second is Iterable) {
      return const IterableEquality<Object?>(IdentityEquality()).equals(first, second);
    }
    return first == second;
  }

  /// 唯一的显示提交点。源声明用于比较与恢复；所有字形、选区和默认语义读取显示值。
  void _commitDisplay(Object? previous, String? display, {TextContent? content, bool translated = false}) {
    var value = _source;
    if (display != null && display != _TextResolution.sourceOf(value)) {
      value = value is TextSpan ? _TextResolution.withText(value, display) : display;
      content = null;
    }
    final sameOwner = previous is String && _plain.isNotEmpty && value is String && value.isNotEmpty;
    _content = content ?? (value is String ? null : .parse(value));
    _plain = value is String ? value : _content!.span.toPlainText(includeSemanticsLabels: false);
    if (sameOwner && _configuredAlpha != null) {
      // text 的 setter 已使变化的段落失效；不要先手动作废一次，也不要丢掉可复用的配置。
      _selectionOrNull?.clearPaintCache();
      // 纯字符串最多由 setText 包一层默认字重；正文有显式字体轴时不能压平这两层。
      final root = _painter.text! as TextSpan;
      final original = root.children?.single.style;
      _painter.text = original?.fontVariations == null
          ? TextSpan(text: _plain, style: root.style)
          : TextSpan(
              style: root.style,
              children: [TextSpan(text: _plain, style: original)],
            );
    } else {
      _invalidateLayout();
    }
    if (!sameOwner) syncSelectionParticipation();
    if (translated) {
      selectionParticipant?.notifySelectionTextReplaced();
    } else {
      selectionParticipant?.notifySelectionContentChanged();
    }
    _host?.markNeedsLayout();
    _host?.markNeedsSemanticsUpdate();
  }

  /// 推送文本专属环境，普通视图不持有这些依赖与状态。
  void updateEnvironment(TextEnvironment environment) {
    if (_environment == environment) return;
    final previous = _environment;
    _environment = environment;
    // 第一次挂载时盒子尚未布局，既没有旧段落，也没有旧语义需要作废。
    if (previous == null && _input == null) return;
    final directionChanged = previous?.direction != environment.direction;
    _invalidateLayout();
    _host!.markNeedsLayout();
    if (directionChanged) _host!.markNeedsSemanticsUpdate();
  }

  /// 系统字体变化不一定改变输入字段，但正式排版和测量副本都必须作废。
  void _fontsChanged() {
    _invalidateLayout();
    if (_host?.attached ?? false) _host!.markNeedsLayout();
  }

  /// 使主排版器的配置失效；仍保留旧输入供读取几何。
  void _invalidatePaint() {
    _configuredAlpha = null;
    _selectionOrNull?.clearPaintCache();
  }

  /// 字体或几何变化使当前排版失效。
  void _invalidateLayout() {
    _invalidatePaint();
    _primary?.markNeedsLayout();
  }

  // 段落测量与绘制

  bool get _plainText => _source is! InlineSpan && _source is! Iterable && !isIcon;

  /// 只有单色正文能直接调低字色，选区、富文本和装饰需要先绘制再统一淡化。
  @override
  bool canPaintOpacity(ResolvedStyle style) =>
      _plainText &&
      selectionParticipant == null &&
      style.textStyle.color != null &&
      style.textBackgroundColor == null &&
      style.textStyle.shadows?.isNotEmpty != true &&
      (style.textDecorationLine == null || style.textDecorationLine == .none);

  double _iconExtent(TextPaintInput input) => input.textScaler.scale(input.style.inheritedBox.iconSize ?? 24);

  /// 绘制、命中与选区共用此原点。默认对齐的正文直接借用布局偏移。
  Offset get textPaintOrigin {
    final origin = _input?.contentOrigin ?? .zero;
    final aligned = _alignment == .zero ? origin : origin + _alignment;
    if (!isIcon) return aligned;
    return aligned.translate((_size.width - _painter.width) / 2, (_size.height - _painter.height) / 2);
  }

  String? get semanticsTextLabel => isIcon ? null : (_content?.span.toPlainText() ?? _plain).replaceAll('\ufffc', '');
  TextOverflow get _overflow => isIcon ? .visible : _input!.style.textOverflow ?? .visible;
  bool get textOverflows =>
      _hasLayout && (_painter.didExceedMaxLines || _painter.width > _size.width || _painter.height > _size.height);
  bool get overflowNeedsClipping => _overflow != .visible && textOverflows;

  /// dry 尺寸和基线共用一次独立排版，不改正式 painter 和子项位置。
  ({Size size, double baseline}) computeDryMetrics(
    BoxConstraints constraints,
    TextPaintInput input, {
    bool fillWidth = false,
    TextBaseline baseline = .alphabetic,
  }) {
    final painter = _probe(input, constraints, fillWidth: fillWidth);
    final size = constraints.loosen().constrain(isIcon ? .square(_iconExtent(input)) : painter.size);
    final distance =
        painter.computeDistanceToActualBaseline(baseline) + (isIcon ? (size.height - painter.height) / 2 : 0);
    return (size: size, baseline: distance);
  }

  @override
  double intrinsicWidth({required bool isMin}) {
    final input = _paintInput();
    if (isIcon) return _iconExtent(input);
    final painter = _probe(input, const .new());
    return isMin ? painter.minIntrinsicWidth : painter.maxIntrinsicWidth;
  }

  @override
  double intrinsicHeight(double width, {required bool isMin}) =>
      computeDryMetrics(.new(maxWidth: width), _paintInput()).size.height;

  @override
  double? actualBaseline(TextBaseline baseline) =>
      textPaintOrigin.dy + _painter.computeDistanceToActualBaseline(baseline);

  @override
  double? dryBaseline(
    BoxConstraints constraints,
    Size contentSize,
    Offset origin,
    TextBaseline baseline, {
    bool fillWidth = false,
  }) {
    final input = _paintInput(origin: origin);
    final metrics = computeDryMetrics(constraints, input, baseline: baseline, fillWidth: fillWidth);
    final alignment = input.style.box.alignment
        ?.resolve(input.textDirection)
        .alongOffset(.new(contentSize.width - metrics.size.width, contentSize.height - metrics.size.height));
    return origin.dy + (alignment?.dy ?? 0) + metrics.baseline;
  }

  void _beginClip(Canvas canvas, Offset origin) {
    if (overflowShader == null) {
      canvas.save();
    } else {
      canvas.saveLayer(origin & _size, .new());
    }
    canvas.clipRect(origin & _size);
  }

  void _endClip(Canvas canvas, Offset origin) {
    if (overflowShader != null) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.drawRect(
        Offset.zero & _size,
        Paint()
          ..blendMode = .modulate
          ..shader = overflowShader,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  // 命中与语义

  @override
  void beginHitTest() => _lastHitIncludedTextContent = false;

  @override
  bool hitTest(BoxHitTestResult result, Offset position) =>
      _lastHitIncludedTextContent = hitTestContent(result, position);

  @override
  MouseCursor get cursor => _lastHitIncludedTextContent && _selectionOrNull?._showsSelectableTextCursor == true
      ? SystemMouseCursors.text
      : .defer;

  /// 先找真实子项，再按字形簇定位片段。选区查询复用此判断，不改变光标命中状态。
  bool hitTestContent(BoxHitTestResult result, Offset position) {
    if (!_hasLayout) return false;
    final origin = textPaintOrigin;
    if (_hasInline && _content!._hitTest(_host!, result, origin, position)) return true;
    final local = position - origin;
    final glyph = _painter.getClosestGlyphForOffset(local);
    if (glyph == null) return false;
    final cluster = glyph.graphemeClusterCodeUnitRange;
    final boxes = boxesForRange(cluster.start, cluster.end);
    if (!boxes.any((box) => _accepts(box.toRect(), local))) return false;
    final span = structure.span.getSpanForPosition(.new(offset: cluster.start));
    // 占位子项没有命中时，不能把它原来的布局盒当作可点击文字挡住后方内容。
    if (span is WidgetSpan) return false;
    if (span is HitTestTarget) result.add(.new(span as HitTestTarget));
    return true;
  }

  bool _accepts(Rect box, Offset point) {
    if (box.contains(point)) return true;
    if (point.dx < box.left || point.dx > box.right) return false;
    final line = _selection._nearestLine(box.center.dy);
    return line != null && point.dy >= line.top && point.dy <= line.bottom;
  }

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! DivTextParentData) child.parentData = DivTextParentData();
  }

  @override
  bool get needsCompositing => false;

  @override
  bool get clipsHitBounds => _hasLayout && overflowNeedsClipping;

  @override
  void visitHitBoundsChildren(void Function(RenderBox child, Offset offset) visitor) {
    if (!_hasInline) return;
    final host = _host!;
    for (var child = host.firstChild; child != null; child = host.childAfter(child)) {
      final data = child.parentData! as DivTextParentData;
      if (data.paintable) visitor(child, textPaintOrigin + data.offset);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = child.parentData! as DivTextParentData;
    final origin = textPaintOrigin + data.offset;
    transform.translateByDouble(origin.dx, origin.dy, 0.0, 1.0);
    transform.scaleByDouble(data.scale, data.scale, 1.0, 1.0);
  }

  @override
  void describeSemantics(SemanticsConfiguration config) {
    final label = semanticsTextLabel;
    final properties = _host!.semantics?.properties;
    if (label == null || properties?.label != null || properties?.attributedLabel != null) return;
    config.label = label;
    config.textDirection = properties?.textDirection ?? _direction(_host!.committedResolvedStyle);
    config.isSemanticBoundary = true;
  }

  // 文档选区：只负责归属和按需创建，几何、复制、快照与着色由同一个适配器处理。

  /// 显式查询选区时才创建适配器。查询本身不会把文字登记到文档。
  SelectionContent get selectionContent => _selection;

  @override
  BoundSelectionParticipant? get selectionParticipant => _selectionOrNull?._participant;

  /// 先探测可选文档，再分配适配器。保留节点换父、文档在原地启用时也会重新登记。
  @override
  void syncSelectionParticipation() {
    final host = _host;
    if (host == null) return;
    final participant = selectionParticipant;
    if (!host.attached) {
      participant?.detachFromSelectionRoot();
    } else if (participant != null) {
      participant.reattachSelectionRoot();
    } else if (hasSelectionRegistrarAbove(host)) {
      _selection._ensureParticipant().reattachSelectionRoot();
      // 从纯文字切换为可选内容后，选区背景与字形需要整体合成。
      if (host.committedResolvedStyle.box.opacity != null) host.markNeedsCompositingBitsUpdate();
    }
  }

  /// 读取实际段落的字形框，不触发文档登记或创建另一套选区缓存。
  List<TextBox> boxesForRange(int start, int end) =>
      !_hasLayout ? const [] : _painter.getBoxesForSelection(.new(baseOffset: start, extentOffset: end));

  /// 测试直接观察实际排版器，避免用盒子布局次数推算文字工作量。
  TextPainter get painterForTest => _painter;
  int get debugSelectionUnclippedOverlayCount => _selectionOrNull?.fullPaintCount ?? 0;
  int get debugSelectionClipRectOverlayCount => _selectionOrNull?.partialPaintCount ?? 0;
}
