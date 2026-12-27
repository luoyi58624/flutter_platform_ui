import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Input, InputState;
import 'package:flutter/widgets.dart' show ConstrainedBox;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../theme.dart';
import '../basic/icon_button.dart';
import 'input_appearance.dart';

/// Material 2 输入框，继承基础 [Input] 的编辑、表单与值绑定，不复制文本状态。
class M2Input extends Input {
  const M2Input({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.placeholder,
    super.placeholderStyle,
    super.style,
    super.caretStyle,
    super.focusNode,
    super.readOnly,
    super.autofocus,
    super.disabled,
    super.scrollController,
    super.tapRegionGroupId,
    super.inputConfiguration,
    super.inlineRules,
    super.onTapDown,
    super.onPressed,
    super.onDoubleTap,
    super.onLongPress,
    super.onFocus,
    super.onBlur,
    super.onKeyEvent,
    super.onAction,
    super.maxLength,
    super.inputFormatters,
    super.obscureText,
    super.obscuringCharacter,
    super.onSubmitted,
    super.onClear,
    this.themeData,
    this.prefix,
    this.suffix,
    this.prefixIcon,
    this.suffixIcon,
    this.clearable = false,
    this.clearIcon,
    this.showPassword = false,
    this.showWordLimit = false,
    this.error = false,
  });

  /// 多行输入，固定行数或自动增高由基础 textarea 的 rows/minLine/maxLine/autosize 控制。
  const M2Input.textarea({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.placeholder,
    super.placeholderStyle,
    super.style,
    super.caretStyle,
    super.focusNode,
    super.readOnly,
    super.autofocus,
    super.disabled,
    super.scrollController,
    super.tapRegionGroupId,
    super.inputConfiguration,
    super.inlineRules,
    super.onTapDown,
    super.onPressed,
    super.onDoubleTap,
    super.onLongPress,
    super.onFocus,
    super.onBlur,
    super.onKeyEvent,
    super.onAction,
    super.maxLength,
    super.inputFormatters,
    super.onSubmitted,
    super.onClear,
    super.rows,
    super.autosize,
    super.minLine,
    super.maxLine,
    this.themeData,
    this.prefix,
    this.suffix,
    this.prefixIcon,
    this.suffixIcon,
    this.clearable = false,
    this.clearIcon,
    this.showWordLimit = false,
    this.error = false,
  }) : showPassword = false,
       super.textarea();

  /// 局部填充/描边配置，优先于祖先和自身样式变量。
  final M2InputThemeData? themeData;

  /// 位于正文起始侧的文字、图标或组件。
  final Object? prefix;

  /// 位于正文结束侧的文字、图标或组件。
  final Object? suffix;

  /// 与 prefix 组合显示的图标。
  final IconData? prefixIcon;

  /// 与 suffix 组合显示的图标。
  final IconData? suffixIcon;

  /// 非空且正在编辑时显示清除按钮，只读/禁用时不显示。
  final bool clearable;

  /// 替换清除图标，不改变基础 clear 的撤销和模型语义。
  final Object? clearIcon;

  /// 显示密码眼睛按钮，默认遮蔽正文；切换时保留选区和输入法连接。
  final bool showPassword;

  /// maxLength 非空时在卡面下方显示已确认字数。
  final bool showWordLimit;

  /// 显式错误描边；表单项的外部错误和校验错误也会自动参与。
  final bool error;

  @override
  InputState createState() => _M2InputState();
}

/// 只组合外壳与附属操作，正文始终是同一个基础编辑器。
class _M2InputState extends InputState {
  M2Input get input => widget as M2Input;
  InputAppearance? _appearance;
  double _width = 0;
  bool _passwordVisible = false;

  @override
  void didUpdateWidget(covariant M2Input oldWidget) {
    // 普通重建保留用户选择；字段切换或禁用时不能把明文状态带给下一份密码。
    if (oldWidget.showPassword != input.showPassword || oldWidget.modelValue != input.modelValue || input.disabled) {
      _passwordVisible = false;
    }
    super.didUpdateWidget(oldWidget);
  }

  bool get _canClear => input.clearable && focused && !disabled && !readOnly && text.isNotEmpty;
  bool get _hasPrefix => input.prefix != null || input.prefixIcon != null;
  bool get _hasTrailingSlot => input.suffix != null || input.suffixIcon != null;
  bool get _hasSuffix => _hasTrailingSlot || _canClear || input.showPassword;

  @override
  Style? get style => _appearance?.field ?? super.style;

  @override
  Style? get placeholderStyle => _appearance?.placeholder.merge(super.placeholderStyle) ?? super.placeholderStyle;

  @override
  CaretStyle? get caretStyle => _appearance?.caret.merge(super.caretStyle) ?? super.caretStyle;

  @override
  String? get obscuringCharacter =>
      input.showPassword ? (_passwordVisible ? null : input.obscuringCharacter ?? '•') : super.obscuringCharacter;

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
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final invalid = input.error || InputAppearance.hasError(context, formError);
    final shared = Div.of(context).getVar<Style>(M2Input);
    final local = shared?.merge(input.style) ?? input.style;
    _appearance = InputAppearance.resolve(
      context,
      style: local,
      themeData: input.themeData,
      error: invalid,
      disabled: disabled,
      singleLine: input.singleLine,
      rows: input.minLine == input.maxLine ? input.minLine : null,
    );
    final editor = !_hasPrefix && !_hasSuffix && !input.clearable
        ? super.build(context)
        : LayoutBuilder(
            builder: (context, constraints) {
              _width = _appearance!.availableWidth(constraints, Directionality.of(context));
              return super.build(context);
            },
          );
    if (!input.showWordLimit || input.maxLength == null) return editor;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        editor,
        ValueListenableBuilder(
          valueListenable: editingValue,
          builder: (context, _, _) => Div(
            style: Style(
              direction: Directionality.maybeOf(context),
              padding: EdgeInsetsDirectional.only(end: 12, top: 4),
              fontSize: 12,
              alignment: AlignmentDirectional.centerEnd,
              color: committedTextLength > input.maxLength!
                  ? InputAppearance.errorInk(Div.of(context))
                  : Div.of(context).currentColor.withValues(alpha: .60),
            ),
            child: '$committedTextLength/${input.maxLength}',
          ),
        ),
      ],
    );
  });

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    if (!input.clearable) return _decorate(context, editable);
    return ValueListenableBuilder(
      valueListenable: editingValue,
      child: editable,
      builder: (context, _, editor) => _decorate(context, editor!),
    );
  }

  /// 先给正文和操作留出宽度，再给前后缀分配有限约束，附属动作出现时不重挂编辑器。
  Widget _decorate(BuildContext context, Widget editor) {
    if (!_hasPrefix && !_hasSuffix && !input.clearable) return editor;
    final canClear = _canClear;
    final width = _width;
    // 120px 窄栏也给正文保留 48，扣除单侧 12px 留白后可放下双倍字号与光标。
    final reserve = InputAppearance.contentReserve(width);
    final buttons = (canClear ? 1 : 0) + (input.showPassword ? 1 : 0);
    final slots = _hasPrefix && _hasTrailingSlot ? 2 : 1;
    final actionWidth = InputAppearance.actionWidth(
      width,
      count: buttons,
      compact: _appearance!.compact,
      reserve: reserve + (_hasPrefix || _hasTrailingSlot ? slots * 36 : 0),
    );
    final slotWidth = math.max(0.0, width - buttons * actionWidth - reserve) / slots;
    return Row(
      crossAxisAlignment: input.singleLine ? .center : .start,
      children: [
        if (_hasPrefix) _slot(context, input.prefix, input.prefixIcon, true, slotWidth),
        Expanded(child: editor),
        if (_hasTrailingSlot) _slot(context, input.suffix, input.suffixIcon, false, slotWidth),
        if (canClear)
          _action(actionWidth, '清除', input.clearIcon ?? Icons.clear, () {
            clear();
            requestEditorFocus();
          }),
        if (input.showPassword)
          _action(
            actionWidth,
            _passwordVisible ? '隐藏密码' : '显示密码',
            _passwordVisible ? Icons.visibility : Icons.visibility_off,
            () {
              setState(() => _passwordVisible = !_passwordVisible);
              requestEditorFocus();
            },
          ),
      ],
    );
  }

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
        top: input.singleLine ? 0 : padding.top,
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          if (child is String && hasRoom)
            Flexible(
              child: Div(
                style: const Style(maxLines: 1, textOverflow: .ellipsis),
                child: child,
              ),
            )
          else if (child != null && hasRoom)
            Flexible(child: Div(child: child)),
          if (icon != null) Icon(icon, size: size),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: slotWidth),
      child: content,
    );
  }

  /// 热区保持编辑焦点；阻止事件冒泡，清除或密码按钮不再执行正文的点击动作。
  Widget _action(double width, String label, Object icon, VoidCallback onTap) => TapRegion(
    groupId: tapRegionGroup,
    child: Div(
      event: Event(onTapDown: (event) => event.stopPropagation(), onTap: (event) => event.stopPropagation()),
      child: M2IconButton(
        icon: icon,
        tooltip: label,
        disabled: disabled,
        style: Style(width: width, height: width, iconSize: _appearance!.field.iconSize),
        onTap: (_) => onTap(),
      ),
    ),
  );
}
