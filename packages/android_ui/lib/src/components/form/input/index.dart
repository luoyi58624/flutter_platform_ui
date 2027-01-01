import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show FormItem, Input, InputState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';

part 'appearance.dart';
part 'm2.dart';
part 'm3.dart';
part 'theme.dart';

/// 输入框复用公共编辑器，Material 只排版前后缀、清除操作与字数提示。
class AndroidInputState extends InputState {
  late AndroidInputThemeData _input;
  double _width = 0;
  bool _passwordVisible = false;

  @override
  void didUpdateWidget(covariant Input oldWidget) {
    // 普通重建保留用户选择；字段切换或禁用时不能把明文状态带给下一份密码。
    if (oldWidget.obscureText != widget.obscureText || oldWidget.modelValue != widget.modelValue || widget.disabled) {
      _passwordVisible = false;
    }
    super.didUpdateWidget(oldWidget);
  }

  bool get _showPassword => widget.obscureText && _input.showPassword == true;
  bool get _clearable => _input.clearable == true;
  bool get _canClear => _clearable && focused && !disabled && !readOnly && buffer.length > 0;
  bool get _hasPrefix => _input.prefix != null || _input.prefixIcon != null;
  bool get _hasTrailingSlot => _input.suffix != null || _input.suffixIcon != null;
  bool get _hasSuffix => _hasTrailingSlot || _canClear || _showPassword;

  @override
  String? get obscuringCharacter => _passwordVisible ? null : super.obscuringCharacter;

  /// 槽位承担边缘留白后，正文不再重复消费该侧 padding。
  @override
  EdgeInsets resolveContentPadding(EdgeInsets padding) {
    final rtl = Directionality.of(context) == .rtl;
    return padding.copyWith(
      left: (rtl ? _hasSuffix : _hasPrefix) ? 0 : padding.left,
      right: (rtl ? _hasPrefix : _hasSuffix) ? 0 : padding.right,
    );
  }

  @override
  Widget build(BuildContext context) {
    final invalid = InputAppearance.hasError(context, formError);
    _input = InputAppearance.of(context, widget.themeData);
    final appearance = _input.resolve(
      context,
      style: widget.style,
      error: invalid,
      disabled: disabled,
      singleLine: widget.singleLine,
      rows: widget.minLine == widget.maxLine ? widget.minLine : null,
    );
    if (!_showPassword) _passwordVisible = false;
    final editor = !_hasPrefix && !_hasSuffix && !_clearable
        ? buildWithTheme(context, appearance)
        : LayoutBuilder(
            builder: (context, constraints) {
              _width = appearance.availableWidth(constraints, Directionality.of(context));
              return buildWithTheme(context, appearance);
            },
          );
    if (_input.showWordLimit != true || widget.maxLength == null) return editor;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        editor,
        ValueListenableBuilder(
          valueListenable: editingValue,
          builder: (context, _, _) => Div(
            style: .new(
              direction: Directionality.maybeOf(context),
              padding: EdgeInsetsDirectional.only(end: 12, top: 4),
              fontSize: 12,
              alignment: AlignmentDirectional.centerEnd,
              color: committedTextLength > widget.maxLength!
                  ? InputAppearance.errorInk(context)
                  : Div.of(context).currentColor.withValues(alpha: .60),
            ),
            child: '$committedTextLength/${widget.maxLength}',
          ),
        ),
      ],
    );
  }

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    if (!_clearable) return _decorate(context, editable);
    return ValueListenableBuilder(
      valueListenable: editingValue,
      child: editable,
      builder: (context, _, editor) => _decorate(context, editor!),
    );
  }

  /// 先给正文和操作留出宽度，再给前后缀分配有限约束，附属动作出现时不重挂编辑器。
  Widget _decorate(BuildContext context, Widget editor) {
    if (!_hasPrefix && !_hasSuffix && !_clearable) return editor;
    final canClear = _canClear;
    final width = _width;
    // 120px 窄栏也给正文保留 48，扣除单侧 12px 留白后可放下双倍字号与光标。
    final reserve = InputAppearance.contentReserve(width);
    final buttons = (canClear ? 1 : 0) + (_showPassword ? 1 : 0);
    final slots = _hasPrefix && _hasTrailingSlot ? 2 : 1;
    final actionWidth = InputAppearance.actionWidth(
      width,
      count: buttons,
      compact: _input.compact ?? false,
      reserve: reserve + (_hasPrefix || _hasTrailingSlot ? slots * 36 : 0),
    );
    final slotWidth = math.max(0.0, width - buttons * actionWidth - reserve) / slots;
    Widget action(String label, Object icon, VoidCallback onTap) =>
        (theme! as AndroidInputThemeData).action(tapRegionGroup, actionWidth, label, icon, disabled ? null : onTap);
    return Row(
      crossAxisAlignment: widget.singleLine ? .center : .start,
      children: [
        if (_hasPrefix) _slot(context, _input.prefix, _input.prefixIcon, true, slotWidth),
        Expanded(child: editor),
        if (_hasTrailingSlot) _slot(context, _input.suffix, _input.suffixIcon, false, slotWidth),
        if (canClear)
          action('清除', Icons.clear, () {
            clear();
            requestEditorFocus();
          }),
        if (_showPassword)
          action(_passwordVisible ? '隐藏密码' : '显示密码', _passwordVisible ? Icons.visibility : Icons.visibility_off, () {
            setState(() => _passwordVisible = !_passwordVisible);
            requestEditorFocus();
          }),
      ],
    );
  }
}

extension on AndroidInputState {
  Widget _slot(BuildContext context, Object? child, IconData? icon, bool start, double slotWidth) {
    final padding = style?.padding?.resolve(Directionality.of(context)) ?? EdgeInsets.zero;
    final rtl = Directionality.of(context) == .rtl;
    final size = icon == null ? 0.0 : math.min(slotWidth, style?.iconSize ?? 24);
    final (:edge, :gap) = InputAppearance.slotInsets(
      slotWidth,
      start != rtl ? padding.left : padding.right,
      icon: size,
    );
    final hasRoom = icon == null || slotWidth >= size + edge + gap + 16;
    final content = Padding(
      padding: EdgeInsetsDirectional.only(
        start: start ? edge : gap,
        end: start ? gap : edge,
        top: widget.singleLine ? 0 : padding.top,
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          if (child != null && hasRoom)
            Flexible(
              child: Div(
                style: child is String ? const .new(maxLines: 1, textOverflow: .ellipsis) : null,
                child: child,
              ),
            ),
          if (icon != null) Icon(icon, size: size),
        ],
      ),
    );
    return Div(
      style: .new(maxWidth: slotWidth),
      child: content,
    );
  }
}
