import 'package:core_widgets/base_widgets.dart' as base show Input;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// Material 2 文本框。输入法、选区、校验和双向绑定均由基础输入组件管理。
/// 显式提供 [style] 或 [placeholderStyle] 时使用调用方的样式。
class Input extends base.Input {
  /// 单行输入，支持密码遮蔽。
  const Input({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.placeholder,
    super.placeholderStyle = _hint,
    super.style = _frame,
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
    super.obscureText = false,
    super.obscuringCharacter,
    super.onSubmitted,
    super.onClear,
  });

  /// 多行输入，支持按内容调整高度。
  const Input.textarea({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.placeholder,
    super.placeholderStyle = _hint,
    super.style = _frame,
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
  }) : super.textarea();

  static const _frame = Style(
    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: Border.all(borderColor: Color(0x66000000)),
    borderRadius: BorderRadius.all(Radius.circular(4)),
    onDark: Style(border: Border.all(borderColor: Color(0x99ffffff))),
    onFocusWithin: Style(border: Border.all(borderColor: Color(0xff3f51b5))),
  );
  static const _hint = Style(
    color: Color(0x99000000),
    onDark: Style(color: Color(0xb3ffffff)),
  );
}
