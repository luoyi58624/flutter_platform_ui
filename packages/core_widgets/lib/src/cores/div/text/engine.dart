import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show FlutterErrorDetails, ValueListenable;
import 'package:flutter/gestures.dart' show HitTestEntry, HitTestTarget;
import 'package:flutter/painting.dart' as flutter show TextPainter;
import 'package:flutter/rendering.dart' hide TextPainter;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show CharacterBoundary;

import '../../../../flutter_widgets.dart' show IconData, Widget, WidgetSpan;
import '../../selection/core/participant.dart';
import '../render/content_sizes.dart';
import '../render/div.dart' show RenderDiv, RenderDivBinding;
import '../../../foundation/benchmark_probe.dart';
import '../style/engin/bit_mask.dart';
import '../render/content.dart';
import '../style/engin/field_spec.dart';
import '../../../styles/style/resolved.dart';
import '../../../styles/style/style.dart';
import 'icon_span.dart' show FontIconSpan;
import 'inline.dart' show InlineSpanProvider, SelfScaledWidgetSpan;
import 'painter.dart';
import 'style_adapter.dart';

export 'style_adapter.dart' show TextStyleAdapter;

part 'resolver.dart';
part 'selection.dart';

/// 内联子项的位置、缩放和省略状态，供宿主绘制变换共用。
class DivTextParentData extends ContainerBoxParentData<RenderBox> {
  /// WidgetSpan 按所在文本字号缩放。
  double scale = 1;

  /// 被省略的占位子项不绘制、不命中。
  bool visible = true;
}

/// 文本布局使用的系统无障碍设置。
typedef TextAccessibility = ({bool bold, double? lineHeight, double? letterSpacing, double? wordSpacing});

/// 宿主未提供系统无障碍覆盖时使用的默认设置。
const TextAccessibility defaultTextAccessibility = (
  bold: false,
  lineHeight: null,
  letterSpacing: null,
  wordSpacing: null,
);

/// 文本环境节点一次提交的默认值；显式段落样式在排版时覆盖这些值。
typedef TextEnvironment = ({
  TextScaler textScaler,
  TextDirection direction,
  ui.Locale? locale,
  TextHeightBehavior? textHeightBehavior,
  TextAccessibility accessibility,
});

/// 宿主提供已提交样式和本次布局环境。
typedef TextPaintInput = ({
  ResolvedStyle style,
  TextDirection textDirection,
  TextScaler textScaler,
  ui.Locale? locale,
  Offset contentOrigin,
  TextAccessibility accessibility,
  StrutStyle? strutStyle,
  TextWidthBasis textWidthBasis,
  TextHeightBehavior? textHeightBehavior,
});

/// 将混排内容归一为片段，只为需要独立节点的组件保留占位。
class TextContent {
  TextContent._(this.span, this.spans);
  final InlineSpan span;
  final List<WidgetSpan> spans;

  /// 渲染层不构造组件。混排中的方向图标和组件由 Element 提供相应占位。
  static List<InlineSpan> inlineChildren(Iterable items, {WidgetSpan Function(Object item)? widgetSpan}) => [
    for (final item in items)
      if (item != null) _convert(item, widgetSpan),
  ];

  static InlineSpan _convert(Object? item, [WidgetSpan Function(Object item)? widgetSpan]) => switch (item) {
    InlineSpan span => span,
    InlineSpanProvider provider => provider.toInlineSpan(),
    IconData icon when icon.matchTextDirection =>
      widgetSpan?.call(icon) ?? (throw FlutterError('方向图标需要 WidgetSpan，请交由 Div 挂载。')),
    IconData icon => FontIconSpan(icon),
    Widget widget => widgetSpan?.call(widget) ?? WidgetSpan(child: widget),
    Iterable items => TextSpan(children: inlineChildren(items, widgetSpan: widgetSpan)),
    RenderObject _ => throw FlutterError('不能将 RenderObject 用作文本混排载荷。'),
    _ => TextSpan(text: item?.toString() ?? ''),
  };

  /// 挂载与排版共用占位顺序，只在内容变化时转换。
  factory TextContent.parse(Object? value) {
    if (value is String) {
      assert(++BenchmarkProbe.plainSourceSpanCount > 0);
      return TextContent._(TextSpan(text: value), const []);
    }
    final span = value is IconData ? TextSpan(text: String.fromCharCode(value.codePoint)) : _convert(value);
    final spans = <WidgetSpan>[];
    span.visitChildren((child) {
      if (child is WidgetSpan) spans.add(child);
      return true;
    });
    return TextContent._(span, spans);
  }
}

/// 自持 TextPainter 的文本内核，仅扩展样式继承与现有选区协议。
class TextEngine extends SelectionContent implements DivContent, LazySelectionParticipantHost {
  /// 只为自绘载荷创建文本内核，Widget 子树始终交给 Element。
  static TextEngine? create(RenderDiv host, Object? payload) {
    if (payload == null) return null;
    assert(() {
      BenchmarkProbe.textLayerInstantiateCount++;
      return true;
    }());
    final engine = TextEngine()..bindHost(host: host);
    try {
      // 首次安装普通字符串没有旧正文、占位或缓存需要作废。布局和语义由
      // RenderDiv.updateContent 在安装后统一标脏；有解析器时仍走正常的显示值绑定。
      if (payload is String && _TextResolution.current == null) {
        engine.rawChild = engine._plain = payload;
        engine.syncSelectionParticipation();
        engine._selectionOrNull?.participant?.notifySelectionContentChanged();
      } else {
        engine.setPayload(payload);
      }
      return engine;
    } catch (_) {
      engine.dispose();
      rethrow;
    }
  }

  /// 富文本按值比较：Text 等每次构建都新建 TextSpan，等值重建不能当成换内容而重新排版、打断拖选。
  /// TextSpan.== 未比较 locale 和 spellOut，后者还影响外部解析资格。
  static bool _samePayload(Object? first, Object? second) {
    if (identical(first, second)) return true;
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

  final _painter = TextPainter();
  // 只有进入可选文档或显式查询选区几何时才需要适配器。排版、绘制和清理不触发创建。
  _TextSelectionAdapter? _selectionOrNull;
  _TextSelectionAdapter get _selection => _selectionOrNull ??= _TextSelectionAdapter(this);
  TextContent? _content;
  _TextBinding? _binding;
  Object? rawChild;
  TextEnvironment? _environment;
  bool _lastHitIncludedTextContent = false;
  RenderDiv? _host;

  /// 绑定子树时只读取占位项，纯字符串无需为此构造原始片段。
  List<WidgetSpan> get widgetSpans => _content?.spans ?? const [];
  List<RenderBox> _children() => widgetSpans.isEmpty ? const [] : _host!.getChildrenAsList();
  TextPaintInput? _input;
  // 排版输入已保存，只有透明度合成策略和全局字重策略可能独立于它发生变化。
  int? _configuredAlpha;
  double? Function(TextStyle)? _configuredWeight;
  String _plain = '';
  Size _size = Size.zero;
  Offset _alignment = Offset.zero;
  BoxConstraints? _constraints;
  ui.Shader? overflowShader;
  double _minWidth = 0;
  int debugSelectionUnclippedOverlayCount = 0;
  int debugSelectionClipRectOverlayCount = 0;
  bool get _icon => rawChild is IconData;

  bool get _plainText => rawChild is! InlineSpan && rawChild is! Iterable && !_icon;

  /// 只有单色正文能直接调低字色，选区、富文本和装饰需要先绘制再统一淡化。
  @override
  bool canPaintOpacity(ResolvedStyle style) =>
      _plainText &&
      _selectionOrNull?.participant == null &&
      style.textStyle.color != null &&
      style.textBackgroundColor == null &&
      style.textStyle.shadows?.isNotEmpty != true &&
      (style.textDecorationLine == null || style.textDecorationLine == TextDecoration.none);

  /// 当前载荷是否为独立字体图标。
  bool get isIcon => _icon;
  @override
  Object? get payload => rawChild;
  double _iconExtent(TextPaintInput input) => input.textScaler.scale(input.style.inheritedBox.iconSize ?? 24);

  /// 纯字符串排版直接生成最终 TextSpan，只有查询原始结构或命中片段时才补建原始树。
  TextContent get structure => _content ??= TextContent.parse(_plain);
  @override
  SelectionParticipant? get selectionParticipant => _selectionOrNull?.participant;
  int get stringPainterLayoutCountForTest => _host!.debugLayoutCount;
  TextPainter get painterForTest => _painter;
  Offset get textPaintOrigin {
    final center = _icon
        ? Offset((_size.width - _painter.width) / 2, (_size.height - _painter.height) / 2)
        : Offset.zero;
    return (_input?.contentOrigin ?? Offset.zero) + _alignment + center;
  }

  String? get semanticsTextLabel => _icon ? null : (_content?.span.toPlainText() ?? _plain).replaceAll('\ufffc', '');
  TextOverflow get _overflow => _icon ? TextOverflow.visible : _input!.style.textOverflow ?? TextOverflow.visible;
  bool get textOverflows =>
      _constraints != null &&
      (_painter.didExceedMaxLines || _painter.width > _size.width || _painter.height > _size.height);
  bool get overflowNeedsClipping => _overflow != TextOverflow.visible && textOverflows;

  /// 绑定宿主；选区参与者在挂载到文档根下时才创建。
  void bindHost({required RenderDiv host}) {
    _host = host;
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  /// 推送文本专属环境，普通视图不持有这些依赖与状态。
  void updateEnvironment(TextEnvironment environment) {
    if (_environment == environment) return;
    final previous = _environment;
    _environment = environment;
    // 第一次挂载时盒子尚未布局，既没有旧段落，也没有旧语义需要作废。
    if (previous == null && _input == null) return;
    final directionChanged = previous?.direction != environment.direction;
    invalidateLayout();
    _host!.markNeedsLayout();
    if (directionChanged) _host!.markNeedsSemanticsUpdate();
  }

  TextDirection _direction(ResolvedStyle style) =>
      style.inheritedBox.direction ?? _environment?.direction ?? TextDirection.ltr;

  ui.FlutterView? _attachedView() {
    for (RenderObject? node = _host?.parent; node != null; node = node.parent) {
      if (node is RenderView) return node.flutterView;
    }
    return null;
  }

  TextPaintInput _paintInput({ResolvedStyle? style, Offset? origin}) {
    assert(++BenchmarkProbe.textInputCount > 0);
    final resolved = style ?? _host!.committedResolvedStyle;
    final options = resolved.textOptions;
    final view = _environment == null ? _attachedView() : null;
    final factor = view?.platformDispatcher.textScaleFactor ?? 1;
    return (
      style: resolved,
      textDirection: _direction(resolved),
      textScaler:
          options?.textScaler ??
          _environment?.textScaler ??
          (_icon || factor == 1 ? TextScaler.noScaling : TextScaler.linear(factor)),
      locale: options?.locale ?? _environment?.locale ?? view?.platformDispatcher.locale,
      accessibility: _environment?.accessibility ?? defaultTextAccessibility,
      strutStyle: options?.strutStyle,
      textWidthBasis: options?.textWidthBasis ?? TextWidthBasis.parent,
      textHeightBehavior: options?.textHeightBehavior ?? _environment?.textHeightBehavior,
      contentOrigin: origin ?? _host!.contentOrigin,
    );
  }

  @override
  bool tryUpdatePayload(Object? value) {
    if (value == null ||
        value is Widget ||
        value is Iterable ||
        value is InlineSpan ||
        widgetSpans.isNotEmpty ||
        _icon != (value is IconData)) {
      return false;
    }
    setPayload(value);
    return true;
  }

  void _fontsChanged() {
    invalidateLayout();
    if (_host?.attached ?? false) _host!.markNeedsLayout();
  }

  /// 等价内容保留缓存；非空换字沿用已解析样式，下一次布局仍校验新环境。
  @override
  void setPayload(Object? value, {TextContent? content, bool contentEquivalent = false}) {
    if (value is Widget || value is RenderObject) {
      throw FlutterError('文本内核只接收自绘载荷，Widget 子树应由 Element 管理。');
    }
    if (value is Iterable) value = value.where((item) => item != null).toList(growable: false);
    if (identical(rawChild, value)) return;
    contentEquivalent = contentEquivalent || _samePayload(rawChild, value);
    if (_host?.managesSlots != true && (value is! String || content != null)) {
      // 只解析一次：校验和显示使用同一批占位，发布模式同样不能静默丢掉 Widget。
      content ??= TextContent.parse(value);
      if (content.spans.isNotEmpty) {
        throw FlutterError('RenderDiv 无 Element，不能接收需要挂载 WidgetSpan 的混排内容。');
      }
    }
    final previous = rawChild;
    final wasPlain = _plainText;
    rawChild = value;
    if (contentEquivalent) return;
    if (wasPlain != _plainText && _host?.committedResolvedStyle.box.opacity != null) {
      _host!.markNeedsCompositingBitsUpdate();
    }
    final display = _binding == null && _TextResolution.current == null ? null : _resolveText(previous: previous);
    _commitDisplay(previous, display, content: content);
  }

  /// 唯一的显示提交点。源声明用于比较与恢复；所有字形、选区和默认语义读取显示值。
  void _commitDisplay(Object? previous, String? display, {TextContent? content, bool translated = false}) {
    var value = rawChild;
    if (display != null && display != _TextResolution.sourceOf(value)) {
      value = value is TextSpan ? _TextResolution.withText(value, display) : display;
      content = null;
    }
    final sameOwner = previous is String && _plain.isNotEmpty && value is String && value.isNotEmpty;
    final configured = sameOwner ? _configuredAlpha : null;
    _content = content ?? (value is String ? null : TextContent.parse(value));
    _plain = value is String ? value : _content!.span.toPlainText(includeSemanticsLabels: false);
    invalidateLayout();
    if (configured != null) {
      // 纯字符串最多由 setText 包一层默认字重；正文有显式字体轴时不能压平这两层。
      final root = _painter.text! as TextSpan;
      final original = root.children?.single.style;
      _painter.text = original?.fontVariations == null
          ? TextSpan(text: _plain, style: root.style)
          : TextSpan(
              style: root.style,
              children: [TextSpan(text: _plain, style: original)],
            );
    }
    _configuredAlpha = configured;
    if (!sameOwner) syncSelectionParticipation();
    if (translated) {
      _selectionOrNull?.participant?.notifySelectionTextReplaced();
    } else {
      _selectionOrNull?.participant?.notifySelectionContentChanged();
    }
    _host?.markNeedsLayout();
    _host?.markNeedsSemanticsUpdate();
  }

  /// 使主排版器的配置失效；仍保留旧输入供读取几何。
  void invalidatePaint() {
    _configuredAlpha = null;
    _selectionOrNull?.clearPaintCache();
  }

  /// 字体或几何变化使当前排版失效。
  void invalidateLayout() {
    _constraints = null;
    invalidatePaint();
    _painter.markNeedsLayout();
  }

  TextStyle _baseStyle(TextPaintInput input) {
    if (!_icon) {
      final style = input.style.effectiveTextStyle();
      final alpha = _textAlpha(input.style);
      if (alpha == 255) return style;
      final color = style.color!;
      return style.copyWith(color: color.withValues(alpha: color.a * alpha / 255));
    }
    final icon = rawChild as IconData;
    return TextStyle(
      inherit: false,
      fontFamily: icon.fontFamily,
      package: icon.fontPackage,
      fontFamilyFallback: icon.fontFamilyFallback,
      fontSize: input.style.inheritedBox.iconSize ?? 24,
      color: input.style.inheritedBox.iconColor,
      height: 1,
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: input.style.textStyle.fontWeight,
      fontVariations: input.style.textStyle.fontVariations,
      shadows: input.style.textStyle.shadows,
    );
  }

  int _textAlpha(ResolvedStyle style) => style.box.opacity == null ? 255 : _host?.contentAlpha(style) ?? 255;

  /// 对照上次实际使用的输入，不为每次布局和绘制另存一份大记录。
  /// 盒尺寸、原点和变量不改变段落配置；透明度可能因选区参与而换合成策略。
  bool _matchesPainter(TextPaintInput next) {
    final old = _input;
    if (old == null || _configuredAlpha == null || _configuredAlpha != _textAlpha(next.style)) return false;
    final a = old.style, b = next.style;
    if (!identical(a, b) &&
        (a.textStyle != b.textStyle ||
            a.textAlign != b.textAlign ||
            a.softWrap != b.softWrap ||
            a.textOverflow != b.textOverflow ||
            a.maxLines != b.maxLines ||
            a.textDecorationLine != b.textDecorationLine ||
            a.textBackgroundColor != b.textBackgroundColor ||
            a.inheritedBox != b.inheritedBox ||
            a.textOptions != b.textOptions))
      return false;
    return old.textDirection == next.textDirection &&
        old.textScaler == next.textScaler &&
        old.locale == next.locale &&
        (_icon ||
            _configuredWeight == TextPainter.fontWeightResolver &&
                old.accessibility == next.accessibility &&
                old.strutStyle == next.strutStyle &&
                old.textWidthBasis == next.textWidthBasis &&
                old.textHeightBehavior == next.textHeightBehavior);
  }

  /// 正式布局和重绘共用配置；测量副本不会污染主排版器的输入。
  bool _updatePainter(TextPaintInput input) {
    if (_matchesPainter(input)) return false;
    assert(++BenchmarkProbe.textPainterConfigureCount > 0);
    _configuredWeight = _icon ? null : TextPainter.fontWeightResolver;
    _configure(_painter, input);
    _configuredAlpha = _textAlpha(input.style);
    return true;
  }

  flutter.TextPainter _configure(TextPainter painter, TextPaintInput input) {
    final style = _baseStyle(input);
    final accessibility = _icon ? defaultTextAccessibility : input.accessibility;
    final lineHeight = accessibility.lineHeight;
    final letterSpacing = accessibility.letterSpacing;
    final wordSpacing = accessibility.wordSpacing;
    final spacing = lineHeight == null && letterSpacing == null && wordSpacing == null
        ? null
        : TextStyle(height: lineHeight, letterSpacing: letterSpacing, wordSpacing: wordSpacing);
    final strut = _icon ? null : input.strutStyle;
    if (_icon) {
      painter.text = TextSpan(text: String.fromCharCode((rawChild as IconData).codePoint), style: style);
    } else if (_content == null && !accessibility.bold && spacing == null) {
      painter.setText(TextSpan(text: _plain, style: style));
    } else {
      painter.setText(
        TextStyleAdapter.resolveSpan(
          structure.span,
          style,
          bold: accessibility.bold,
          spacing: spacing,
          icons: input.style.inheritedBox,
        ),
      );
    }
    return painter
      ..textAlign = _icon ? TextAlign.center : input.style.textAlign ?? TextAlign.start
      ..textDirection = input.textDirection
      ..textScaler = input.textScaler
      ..locale = input.locale
      ..strutStyle = lineHeight == null ? strut : strut?.merge(StrutStyle(height: lineHeight))
      ..textWidthBasis = _icon ? TextWidthBasis.parent : input.textWidthBasis
      ..textHeightBehavior = _icon ? null : input.textHeightBehavior
      ..maxLines = _icon ? 1 : input.style.maxLines
      ..ellipsis = input.style.textOverflow == TextOverflow.ellipsis ? '…' : null;
  }

  double _maxWidth(TextPaintInput input, double width) {
    final style = input.style;
    return !_icon && (style.softWrap != false || style.textOverflow == TextOverflow.ellipsis) ? width : double.infinity;
  }

  List<PlaceholderDimensions> _placeholders(
    flutter.TextPainter painter,
    BoxConstraints available, {
    required bool dry,
  }) {
    final spans = widgetSpans;
    if (spans.isEmpty) return const [];
    final children = _children();
    final fonts = <double>[];
    painter.text!.visitChildren((span) {
      if (span is WidgetSpan) fonts.add(span.style?.fontSize ?? 14);
      return true;
    });
    final out = <PlaceholderDimensions>[];
    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      final child = children[i];
      final scale = switch (span) {
        SelfScaledWidgetSpan() => 1.0,
        _ when fonts[i] == 0 => 0.0,
        _ => painter.textScaler.scale(fonts[i]) / fonts[i],
      };
      final constraints = available.loosen() / (scale == 0 ? 1 : scale);
      final size = dry ? child.getDryLayout(constraints) : (child..layout(constraints, parentUsesSize: true)).size;
      if (!dry) (child.parentData! as DivTextParentData).scale = scale;
      final baseline = span.alignment == PlaceholderAlignment.baseline
          ? (dry ? child.getDryBaseline(constraints, span.baseline!) : child.getDistanceToBaseline(span.baseline!)) ??
                size.height
          : null;
      out.add(
        PlaceholderDimensions(
          size: size * scale,
          alignment: span.alignment,
          baseline: span.baseline,
          baselineOffset: baseline == null ? null : baseline * scale,
        ),
      );
    }
    return out;
  }

  /// 普通文本和富文本使用同一条真实布局路径。
  Size layoutContent(BoxConstraints constraints, TextPaintInput input, {bool fillWidth = false}) {
    _updatePainter(input);
    final inline = widgetSpans.isNotEmpty;
    if (inline) _painter.setPlaceholderDimensions(_placeholders(_painter, constraints, dry: false));
    _minWidth = fillWidth && input.style.box.alignment == null && constraints.hasBoundedWidth
        ? constraints.maxWidth
        : 0;
    _painter.layout(minWidth: _minWidth, maxWidth: _maxWidth(input, constraints.maxWidth));
    _constraints = constraints;
    _input = input;
    final measured = _icon ? Size.square(_iconExtent(input)) : _painter.size;
    _size = measured.width <= constraints.maxWidth && measured.height <= constraints.maxHeight
        ? measured
        : constraints.loosen().constrain(measured);
    _selectionOrNull?.clearPaintCache();
    // inlinePlaceholderBoxes 会向段落查询几何；没有 WidgetSpan 就不跨这层边界。
    if (inline) {
      final boxes = _painter.inlinePlaceholderBoxes ?? const <TextBox>[];
      final children = _children();
      for (var i = 0; i < children.length; i++) {
        final data = children[i].parentData! as DivTextParentData;
        data.visible = i < boxes.length;
        data.offset = data.visible ? Offset(boxes[i].left, boxes[i].top) : Offset.zero;
      }
    }
    _updateFade(input);
    return _size;
  }

  /// dry/intrinsic 使用常驻测量副本，不改主排版及子项位置；配置未变时直接复制已解析的文本。
  flutter.TextPainter _probe(TextPaintInput input, BoxConstraints constraints, {bool fillWidth = false}) {
    final painter = _matchesPainter(input) ? _painter.syncMeasurer() : _configure(_painter.measurer, input);
    painter.setPlaceholderDimensions(_placeholders(painter, constraints, dry: true));
    final tight = fillWidth && input.style.box.alignment == null && constraints.hasBoundedWidth;
    return painter
      ..layout(minWidth: tight ? constraints.maxWidth : 0, maxWidth: _maxWidth(input, constraints.maxWidth));
  }

  /// dry 尺寸和基线共用一次独立排版，不改正式 painter 和子项位置。
  ({Size size, double baseline}) computeDryMetrics(
    BoxConstraints constraints,
    TextPaintInput input, {
    bool fillWidth = false,
    TextBaseline baseline = TextBaseline.alphabetic,
  }) {
    final painter = _probe(input, constraints, fillWidth: fillWidth);
    final size = constraints.loosen().constrain(_icon ? Size.square(_iconExtent(input)) : painter.size);
    final distance =
        painter.computeDistanceToActualBaseline(baseline) + (_icon ? (size.height - painter.height) / 2 : 0);
    return (size: size, baseline: distance);
  }

  ContentSizes computeIntrinsicSizes(double width, TextPaintInput input) {
    if (_icon) return ContentSizes(_iconExtent(input), _iconExtent(input));
    final painter = _probe(input, const BoxConstraints());
    return ContentSizes(painter.minIntrinsicWidth, painter.maxIntrinsicWidth);
  }

  double _intrinsicHeight(TextPaintInput input, double width) =>
      computeDryMetrics(BoxConstraints(maxWidth: width), input).size.height;

  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      textPaintOrigin.dy + _painter.computeDistanceToActualBaseline(baseline);
  void _refresh(TextPaintInput input) {
    if (_constraints == null) return;
    final changed = _updatePainter(input);
    _input = input;
    if (!changed) return;
    _painter.layout(minWidth: _minWidth, maxWidth: _maxWidth(input, _constraints!.maxWidth));
    _selectionOrNull?.clearPaintCache();
  }

  void _updateFade(TextPaintInput input) {
    overflowShader = null;
    if (_overflow != TextOverflow.fade || !textOverflows) return;
    final probe = TextPainter(
      text: TextSpan(text: '…', style: _painter.text!.style),
      textDirection: input.textDirection,
      textScaler: input.textScaler,
      locale: input.locale,
    )..layout();
    final horizontal = _painter.width > _size.width;
    final start = horizontal
        ? Offset(input.textDirection == TextDirection.rtl ? probe.width : _size.width - probe.width, 0)
        : Offset(0, _size.height - probe.height / 2);
    final end = horizontal
        ? Offset(input.textDirection == TextDirection.rtl ? 0 : _size.width, 0)
        : Offset(0, _size.height);
    overflowShader = ui.Gradient.linear(start, end, const [Color(0xffffffff), Color(0x00ffffff)]);
    probe.dispose();
  }

  /// 选中字形只绘制一次；占位 Widget 在所有文字层之外绘制。
  void paintContent(
    PaintingContext context,
    Offset offset,
    TextPaintInput input, {
    TextRange? selection,
    Color? selectionColor,
    Color? selectionTextColor,
  }) {
    _refresh(input);
    final canvas = context.canvas;
    final origin = offset + textPaintOrigin;
    if (overflowNeedsClipping) {
      if (overflowShader == null) {
        canvas.save();
      } else {
        canvas.saveLayer(origin & _size, Paint());
      }
      canvas.clipRect(origin & _size);
    }
    final mirror = _icon && (rawChild as IconData).matchTextDirection && input.textDirection == .rtl;
    if (mirror) {
      canvas.save();
      canvas.translate(origin.dx * 2 + _painter.width, 0);
      canvas.scale(-1, 1);
    }
    if (selection == null) {
      _painter.paint(canvas, origin);
    } else {
      _selection.paintText(
        canvas,
        offset,
        selection: selection,
        selectionColor: selectionColor,
        selectionTextColor: selectionTextColor,
      );
    }
    if (mirror) canvas.restore();
    for (final child in _children()) {
      final data = child.parentData! as DivTextParentData;
      if (!data.visible || data.scale == 0) continue;
      context.pushTransform(
        _host!.needsCompositing,
        origin + data.offset,
        Matrix4.diagonal3Values(data.scale, data.scale, 1),
        (inner, off) => inner.paintChild(child, off),
      );
    }
    if (overflowNeedsClipping) {
      if (overflowShader != null) {
        canvas.save();
        canvas.translate(origin.dx, origin.dy);
        canvas.drawRect(
          Offset.zero & _size,
          Paint()
            ..blendMode = BlendMode.modulate
            ..shader = overflowShader,
        );
        canvas.restore();
      }
      canvas.restore();
    }
  }

  /// 按官方 span 字符位置交给框架派发事件，先命中真实占位子项。
  bool hitTestContent(BoxHitTestResult result, Offset position) {
    if (_constraints == null) return false;
    final local = position - textPaintOrigin;
    for (final child in _children().reversed) {
      final data = child.parentData! as DivTextParentData;
      if (!data.visible || data.scale == 0) continue;
      if (result.addWithPaintTransform(
        transform: Matrix4.translationValues(
          textPaintOrigin.dx + data.offset.dx,
          textPaintOrigin.dy + data.offset.dy,
          0,
        )..scaleByDouble(data.scale, data.scale, 1, 1),
        position: position,
        hitTest: (r, p) => child.hitTest(r, position: p),
      )) {
        return true;
      }
    }
    final glyph = _painter.getClosestGlyphForOffset(local);
    if (glyph == null) return false;
    final boxes = _painter.getBoxesForSelection(
      TextSelection(
        baseOffset: glyph.graphemeClusterCodeUnitRange.start,
        extentOffset: glyph.graphemeClusterCodeUnitRange.end,
      ),
    );
    if (!boxes.any((box) => _accepts(box.toRect(), local))) return false;
    final span = structure.span.getSpanForPosition(TextPosition(offset: glyph.graphemeClusterCodeUnitRange.start));
    // 占位子项没有命中时，不能把它原来的布局盒当作可点击文字挡住后方内容。
    if (span is WidgetSpan) return false;
    if (span is HitTestTarget) result.add(HitTestEntry(span as HitTestTarget));
    return true;
  }

  bool _accepts(Rect box, Offset point) {
    if (box.contains(point)) return true;
    final line = _selection._nearestLine(box.center.dy);
    return line != null &&
        point.dx >= box.left &&
        point.dx <= box.right &&
        point.dy >= line.top &&
        point.dy <= line.bottom;
  }

  /// 选择协议由独立适配对象实现，保留文本引擎现有的查询入口。
  /// 先探测可选文档，再分配适配器。保留节点换父、文档在原地启用时也会重新登记。
  @override
  void syncSelectionParticipation() {
    final host = _host;
    if (host == null) return;
    final participant = _selectionOrNull?.participant;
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

  @override
  Rect? get selectionHitTestBounds => _selection.selectionHitTestBounds;

  @override
  bool selectionContainsLocalPosition(Offset localPosition) => _selection.selectionContainsLocalPosition(localPosition);

  @override
  int get selectionTextLength => _selection.selectionTextLength;

  /// 保留原文字素边界，不过滤内联占位符与零宽字符。
  @override
  CharacterBoundary get selectionCharacterBoundary => _selection.selectionCharacterBoundary;

  @override
  int selectionOffsetForLocalPosition(Offset position, {required double fallbackHalfWidth}) =>
      _selection.selectionOffsetForLocalPosition(position, fallbackHalfWidth: fallbackHalfWidth);

  @override
  String selectionTextForRange(TextRange range) => _selection.selectionTextForRange(range);

  @override
  SelectionTextSnapshot captureSelectionText() => _selection.captureSelectionText();

  @override
  TextRange selectionWordBoundaryAt(int offset) => _selection.selectionWordBoundaryAt(offset);

  @override
  SelectionCaretGeometry? selectionCaretGeometryAt(int offset) => _selection.selectionCaretGeometryAt(offset);

  @override
  SelectionLineGeometry? selectionLineGeometryAt(int offset, {required double fallbackWidth}) =>
      _selection.selectionLineGeometryAt(offset, fallbackWidth: fallbackWidth);

  @override
  List<Rect> selectionPaintRectsForRange(TextRange range) => _selection.selectionPaintRectsForRange(range);

  @override
  List<Rect> adjustedSelectionPaintRectsForRange(TextRange range, {required Size nodeSize}) =>
      _selection.adjustedSelectionPaintRectsForRange(range, nodeSize: nodeSize);

  @override
  void paintSelectionRange(Canvas canvas, Offset offset, TextRange range, Color color, {required Size nodeSize}) =>
      _selection.paintSelectionRange(canvas, offset, range, color, nodeSize: nodeSize);

  List<TextBox> getBoxesForSelectionForTest(int start, int end) => _selection.getBoxesForSelectionForTest(start, end);

  /// 测试读取选中文字前景色覆盖后的文本树。
  InlineSpan? selectedTextOverlaySpanForTest() => _selection.selectedTextOverlaySpanForTest();

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! DivTextParentData) child.parentData = DivTextParentData();
  }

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

  @override
  void finishLayout(Size contentSize) {
    // 同一轮真实排版已经保存了内容原点、环境和最终样式，不再组装一次输入。
    final input = _input!;
    _alignment =
        input.style.box.alignment
            ?.resolve(input.textDirection)
            .alongOffset(Offset(contentSize.width - _size.width, contentSize.height - _size.height)) ??
        .zero;
    _selectionOrNull?.participant?.notifySelectionGeometryChanged();
  }

  @override
  double intrinsicWidth({required bool isMin}) {
    final sizes = computeIntrinsicSizes(double.infinity, _paintInput());
    return isMin ? sizes.minContent : sizes.maxContent;
  }

  @override
  double intrinsicHeight(double width, {required bool isMin}) => _intrinsicHeight(_paintInput(), width);

  @override
  double? actualBaseline(TextBaseline baseline) => computeDistanceToActualBaseline(baseline);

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
        .alongOffset(Offset(contentSize.width - metrics.size.width, contentSize.height - metrics.size.height));
    return origin.dy + (alignment?.dy ?? 0) + metrics.baseline;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final participant = _selectionOrNull?.participant;
    final range = participant?.currentSelectionRange;
    // 组件的环境变更会失效布局。独立盒没有这种通知，仍从当前 View 读取。
    final layout = _input;
    final reuse =
        layout != null &&
        _environment != null &&
        _constraints != null &&
        identical(layout.style, _host!.committedResolvedStyle);
    paintContent(
      context,
      offset,
      reuse ? layout : _paintInput(),
      selection: range,
      selectionColor: range == null ? null : participant!.effectiveSelectionBgColor,
      selectionTextColor: range == null ? null : participant!.effectiveSelectionTextColor,
    );
  }

  @override
  void beginHitTest() => _lastHitIncludedTextContent = false;

  @override
  bool hitTest(BoxHitTestResult result, Offset position) =>
      _lastHitIncludedTextContent = hitTestContent(result, position);

  @override
  MouseCursor get cursor => _lastHitIncludedTextContent && _selectionOrNull?._showsSelectableTextCursor == true
      ? SystemMouseCursors.text
      : MouseCursor.defer;

  @override
  bool get needsCompositing => false;

  @override
  bool get clipsHitBounds => _constraints != null && overflowNeedsClipping;

  @override
  void visitHitBoundsChildren(void Function(RenderBox child, Offset offset) visitor) {
    for (final child in _children()) {
      final data = child.parentData! as DivTextParentData;
      if (data.visible && data.scale != 0) visitor(child, textPaintOrigin + data.offset);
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

  @override
  void styleCommit(ResolvedStyle previous, ResolvedStyle current, FieldMask changedMask) {
    final directionChanged = previous.inheritedBox.direction != current.inheritedBox.direction;
    if (directionChanged ||
        previous.textOptions != current.textOptions ||
        FieldMask.and(changedMask, textLayoutAffectingMask).isNotEmpty) {
      invalidateLayout();
      _host!.markNeedsLayout();
    } else if (FieldMask.and(changedMask, textGroupMask).isNotEmpty) {
      invalidatePaint();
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
    _painter.dispose();
    _host = null;
  }
}
