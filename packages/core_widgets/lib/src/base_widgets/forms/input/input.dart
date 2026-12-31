import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart';

import '../../app/index.dart' show Tokens;
import '../form/form.dart' show FormEditor;
import '../form/index.dart' show FormModelValueMixin, RequiredFormRule;

part 'editable.dart';
part 'input_number.dart';
part 'style.dart';

/// [Tokens.input]：文本、数字及选择字段共用同一份主题。显式样式和开关优先。
@immutable
class const InputThemeData({
  /// 输入区域的基础样式。
  final Style? style,

  /// 占位样式。
  final Style? placeholderStyle,

  /// 光标样式。
  final CaretStyle? caretStyle,

  /// 使用填充外观而非描边。
  final bool? filled,

  /// 使用紧凑尺寸，未指定时由字段选择。
  final bool? compact,
}) implements ElMergeModel<InputThemeData> {
  @override
  InputThemeData merge(InputThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          placeholderStyle: placeholderStyle?.merge(other.placeholderStyle) ?? other.placeholderStyle,
          caretStyle: caretStyle?.merge(other.caretStyle) ?? other.caretStyle,
          filled: other.filled ?? filled,
          compact: other.compact ?? compact,
        );
}

/// 文本输入框。使用 [value] 提供初值，或用 [modelValue] 双向绑定字符串。
///
/// 两者都不传时，可由上层 FormItem 接管。多行输入使用 [Input.textarea]。
/// [style] 替换整个输入区域外观；嵌入已有边框的组合控件时可传空样式。
class Input extends _InputBase<String> {
  /// 单行输入，用户键入或粘贴的换行符会被移除。
  const Input({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.placeholder,
    super.placeholderStyle,
    super.themeData,
    super.style,
    super.caretStyle,
    super.focusNode,
    super.readOnly,
    super.autofocus,
    super.disabled,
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
    this.maxLength,
    this.inputFormatters,
    this.obscureText = false,
    super.obscuringCharacter,
    this.onSubmitted,
    this.onClear,
  }) : assert(maxLength == null || maxLength >= 0),
       super(maxLine: 1);

  /// 多行输入，默认显示两行。设置 [autosize] 随内容增高，或用 [minLine] 和 [maxLine] 指定范围。
  ///
  /// 未指定行数范围时 [rows] 为初始行数。至少需要两行才能用相同的上下限固定高度，
  /// 因为编辑器保留 maxLine = 1 表示单行模式。
  const Input.textarea({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.placeholder,
    super.placeholderStyle,
    super.themeData,
    super.style,
    super.caretStyle,
    super.focusNode,
    super.readOnly,
    super.autofocus,
    super.disabled,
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
    this.maxLength,
    this.inputFormatters,
    this.onSubmitted,
    this.onClear,
    int rows = 2,
    bool autosize = false,
    int? minLine,
    int? maxLine,
  }) : assert(rows > 0),
       assert(maxLength == null || maxLength >= 0),
       assert(maxLine == null || maxLine > 1),
       obscureText = false,
       super(minLine: minLine ?? rows, maxLine: maxLine ?? (autosize || minLine != null || rows == 1 ? null : rows));

  /// 用户输入的 UTF-16 长度上限，程序改值不受限制。
  final int? maxLength;

  /// 用户输入的格式化规则，输入法组字确认后执行。
  final List<TextInputFormatter>? inputFormatters;

  /// 遮蔽单行正文，默认使用圆点，可通过 [obscuringCharacter] 修改。
  final bool obscureText;

  /// 完成、前往、搜索、发送动作确认组字后、失焦前通知当前全文。
  final ValueChanged<String>? onSubmitted;

  /// 调用 [InputState.clear] 清空正文并同步模型后通知。
  final VoidCallback? onClear;

  @override
  InputState createState() => InputState();
}

/// 文本输入框状态；可通过 GlobalKey 清空、选中、替换文本或操作撤销历史。
class InputState extends _InputBaseState<Input, String> {
  @override
  String get defaultValue => '';

  @override
  String? coerceFormValue(Object? raw) => raw?.toString();

  @override
  String _toContent(String value) => value;

  @override
  String _toValue(String content) => content;

  @override
  EditableInputRules get inputRules =>
      (maxLength: widget.maxLength, inputFormatters: widget.inputFormatters ?? const []);

  @override
  String? get obscuringCharacter => widget.obscureText ? widget.obscuringCharacter ?? '•' : null;

  @override
  void clear() {
    setValue(defaultValue);
    // 模型原本为空时仍可能有尚未提交的候选。
    _syncContent();
    widget.onClear?.call();
  }

  @override
  void didPerformAction(TextInputAction action) {
    super.didPerformAction(action);
    switch (action) {
      case TextInputAction.done || TextInputAction.go || TextInputAction.search || TextInputAction.send:
        widget.onSubmitted?.call(text);
      default:
        break;
    }
  }

  // 组字期间保持同步坐标，避免输入法因窗口平移而丢失候选。
  bool _imeWholeText = true;

  /// 短文本向输入法同步全文，长文本沿用编辑器的选区窗口。
  @override
  TextRange imeWindow() {
    final length = buffer.length;
    if (!isComposing || length > 2 * editableImeMaxCodeUnits) {
      _imeWholeText = length <= editableImeMaxCodeUnits;
    }
    return _imeWholeText ? TextRange(start: 0, end: length) : super.imeWindow();
  }

  @override
  int? get semanticValueLimit => null;
}
