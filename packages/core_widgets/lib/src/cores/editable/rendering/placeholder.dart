import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' hide TextPainter;

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style;
import '../../div/text/painter.dart';
import 'line.dart' show EditableScope;

/// 文本为空时由编辑器绘制的占位文字。
///
/// 排版跟随正文的样式、方向、对齐、缩放和行高；只负责绘制，不参与命中、选区和语义，
/// 点击会落到下方的正文上。

class EditablePlaceholder extends LeafRenderObjectWidget {
  /// 创建占位文字，[style] 合并在正文样式之后。
  const EditablePlaceholder({super.key, required this.scope, required this.text, required this.singleLine, this.style});

  /// 正文共享状态，提供样式、方向、行高和当前文本。
  final EditableScope scope;

  /// 占位文字。
  final String text;

  /// 是否单行：单行时超长省略，多行时按宽度换行。
  final bool singleLine;

  /// 占位文字样式，只读取文字相关字段。
  final Style? style;

  @override
  RenderEditablePlaceholder createRenderObject(BuildContext context) =>
      RenderEditablePlaceholder(scope, text, singleLine, style);

  @override
  void updateRenderObject(BuildContext context, RenderEditablePlaceholder renderObject) {
    renderObject
      ..scope = scope
      ..text = text
      ..singleLine = singleLine
      ..style = style;
  }
}

/// 绘制占位文字；文本非空时保留排版结果但不绘制。
class RenderEditablePlaceholder extends RenderBox {
  /// 创建占位渲染对象。
  RenderEditablePlaceholder(this._scope, this._text, this._singleLine, Style? style)
    : _declared = Style.toTextStyle(style),
      _layoutRevision = _scope.layoutRevision,
      _empty = _scope.buffer.length == 0;

  /// 已排版的占位文字。
  final TextPainter painter = TextPainter();

  /// 当前是否显示：组字中的文本同样占据输入区，按实际长度判断。
  bool get visible => _empty;
  bool _empty;

  int _layoutRevision;
  TextStyle? _bodyStyle;

  EditableScope _scope;
  set scope(EditableScope value) {
    if (identical(value, _scope)) return;
    if (attached) _unbind();
    _scope = value;
    _layoutRevision = value.layoutRevision;
    if (attached) _bind();
    _syncEmpty();
    markNeedsLayout();
  }

  String _text;
  set text(String value) {
    if (value == _text) return;
    _text = value;
    markNeedsLayout();
  }

  bool _singleLine;
  set singleLine(bool value) {
    if (value == _singleLine) return;
    _singleLine = value;
    markNeedsLayout();
  }

  // 调用方每次构建可能给出新的 Style，按转换后的文字样式比较，避免无谓重排。
  TextStyle _declared;
  set style(Style? value) {
    final declared = Style.toTextStyle(value);
    if (declared == _declared) return;
    _declared = declared;
    markNeedsLayout();
  }

  void _bind() {
    _scope.addListener(_handleScopeChanged);
    _scope.buffer.addListener(_syncEmpty);
  }

  void _unbind() {
    _scope.removeListener(_handleScopeChanged);
    _scope.buffer.removeListener(_syncEmpty);
  }

  // 光标闪烁等通知不影响占位，只有排版配置变化才重排。
  void _handleScopeChanged() {
    if (_layoutRevision == _scope.layoutRevision && _bodyStyle == _scope.config.style) return;
    _layoutRevision = _scope.layoutRevision;
    // 回退字体到达时样式与文字可能不变，必须同时清除段落里的旧字形。
    painter.markNeedsLayout();
    markNeedsLayout();
  }

  // 显隐只影响绘制，输入首字和删空都不重新排版。
  void _syncEmpty() {
    final empty = _scope.buffer.length == 0;
    if (empty == _empty) return;
    _empty = empty;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _bind();
    _syncEmpty();
  }

  @override
  void detach() {
    _unbind();
    super.detach();
  }

  @override
  void dispose() {
    painter.dispose();
    super.dispose();
  }

  // 与正文字体度量一致时直接用正文的强制行高，首行基线与光标完全重合；
  // 否则以正文的实际行距合成不强制的 strut 作为下限，基线在占位字号不超过正文时仍然对齐，大字号也不会叠行。
  StrutStyle _strut(TextStyle body, TextStyle style) {
    final same =
        style.fontSize == body.fontSize &&
        style.height == body.height &&
        style.fontFamily == body.fontFamily &&
        listEquals(style.fontFamilyFallback, body.fontFamilyFallback) &&
        style.leadingDistribution == body.leadingDistribution;
    if (same) return _scope.strut;
    final scope = _scope;
    final pitch = scope.linePitch;
    // 行距就是正文自身的行高时保持原样，只有绝对行高或单行定高改变了行距才合成。
    if (scope.config.lineHeight == null && (pitch <= 0 || (pitch - scope.baseLineHeight).abs() < 1e-9)) {
      return StrutStyle.fromTextStyle(body);
    }
    return scope.strutFor(pitch > 0 ? pitch : scope.baseLineHeight, force: false);
  }

  @override
  void performLayout() {
    final config = _scope.config;
    _bodyStyle = config.style;
    final style = config.style.merge(_declared);
    painter
      ..setText(TextSpan(text: _text, style: style))
      ..textDirection = config.direction
      ..textAlign = config.align
      ..textScaler = config.scaler
      ..strutStyle = _strut(config.style, style)
      ..maxLines = _singleLine ? 1 : null
      ..ellipsis = _singleLine ? '…' : null
      ..layout(minWidth: constraints.minWidth, maxWidth: constraints.maxWidth);
    size = constraints.constrain(Size(painter.width, painter.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_empty) painter.paint(context.canvas, offset);
  }
}
