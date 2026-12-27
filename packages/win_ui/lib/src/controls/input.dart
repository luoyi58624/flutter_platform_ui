import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, Input, InputState;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart' show ConstrainedBox;

import 'input_frame.dart';
import 'skin.dart';
import 'symbol.dart';

/// 紧凑的 Windows 编辑框。换肤只改变卡面，不重建输入法、选区或撤销历史。
class WinInput extends Input {
  const WinInput({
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
    super.onPressed,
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
    this.clearable = false,
    this.error = false,
    this.prefix,
    this.suffix,
  });

  /// 固定行数或按输入自动增高的文本框。
  const WinInput.textarea({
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
    super.onPressed,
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
    this.clearable = false,
    this.error = false,
    this.prefix,
    this.suffix,
  }) : super.textarea();

  /// 非空时显示清除命令，禁用或只读状态下隐藏。
  final bool clearable;

  /// 标出输入错误而不替换正文。
  final bool error;

  /// 沿输入方向排列的辅助图标或自定义内容。
  final Widget? prefix;
  final Widget? suffix;

  @override
  InputState createState() => _WinInputState();
}

class _WinInputState extends InputState {
  WinInput get field => widget as WinInput;
  InputFrame? _frame;
  double _width = 0;

  @override
  Style? get style => _frame?.frame ?? super.style;

  @override
  CaretStyle get defaultCaretStyle => super.defaultCaretStyle.merge(_frame?.caret);

  @override
  Style? get placeholderStyle => Style(color: _frame?.hint).merge(super.placeholderStyle);

  @override
  Widget build(BuildContext context) {
    _frame = InputFrame(
      context,
      field.style,
      error: field.error || formError?.isNotEmpty == true,
      singleLine: field.singleLine,
      fixed: field.minLine == field.maxLine ? field.minLine : null,
    );
    if (!field.clearable && field.prefix == null && field.suffix == null) return super.build(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = _frame!.width(constraints);
        return super.build(context);
      },
    );
  }

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    if (!field.clearable && field.prefix == null && field.suffix == null) return editable;
    // 给正文保留一个字、插入点和内边距。窄窗先收紧附属间距，清除键仍保留独立命中区。
    final free = _width - math.min(56.0, _width * .55);
    final slots = (field.prefix == null ? 0 : 1) + (field.suffix == null ? 0 : 1);
    Widget content(Widget editor) {
      final clear = field.clearable && !readOnly && !disabled && text.isNotEmpty;
      final action = clear ? math.min(22.0, free) : 0.0;
      final limit = (free - action) / math.max(slots, 1);
      final edge = math.min(6.0, limit / 5);
      final gap = math.min(1.0, limit / 12);
      Widget slot(Widget child, bool prefix) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: limit),
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: prefix ? edge : gap, end: prefix ? gap : edge),
          child: child,
        ),
      );
      return Row(
        crossAxisAlignment: field.singleLine ? .center : .start,
        children: [
          if (field.prefix case final prefix?) slot(prefix, true),
          Expanded(child: editor),
          if (clear)
            Padding(
              padding: EdgeInsets.only(top: _frame!.clearTop),
              child: _clearButton(context, action),
            ),
          if (field.suffix case final suffix?) slot(suffix, false),
        ],
      );
    }

    if (!field.clearable) return content(editable);
    return ValueListenableBuilder(
      valueListenable: editingValue,
      child: editable,
      builder: (context, _, editor) => content(editor!),
    );
  }

  /// 清除动作保留键盘连接，不向正文再次派发点击。
  Widget _clearButton(BuildContext context, double width) {
    final skin = ControlSkin.of(context);
    return TapRegion(
      groupId: tapRegionGroup,
      child: StopPropagation(
        child: Button(
          semanticLabel: '清除',
          style: Style(
            width: width,
            height: 22,
            iconSize: 14,
            alignment: .center,
            cursor: SystemMouseCursors.click,
            onHover: Style(bgColor: skin.accent.withValues(alpha: .15)),
            onTap: Style(bgColor: skin.accent.withValues(alpha: .25)),
            onFocusVisible: skin.focus,
          ),
          onTap: (e) {
            e.stopPropagation();
            clear();
            requestEditorFocus();
          },
          child: WinIcon(.close, size: 13, color: _frame?.frame.color ?? skin.ink),
        ),
      ),
    );
  }
}
