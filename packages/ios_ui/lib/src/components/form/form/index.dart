import 'package:core_widgets/base_widgets.dart' show Form, FormItem, FormItemThemeData, FormState, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show TextInputConfiguration, TextInputFormatter;

import '../../../app/index.dart';
import '../../data/list_section/index.dart';
import '../../skin/index.dart';
import '../text_field/index.dart';

/// iOS 表单。复用基础表单的字段注册、输入法提交、首错定位和模型重置。
class CupertinoForm extends Form {
  /// model 是可写的业务数据。保持同一个 Map 实例，reset 会恢复接入时的值。
  const CupertinoForm({super.key, required super.model, super.rules, required super.child});

  /// 在子控件的回调里获取表单状态，调用 submit、setField 或 reset。
  static CupertinoFormState of(BuildContext context) =>
      context.findAncestorStateOfType<CupertinoFormState>() ?? (throw FlutterError('未找到 CupertinoForm。'));

  @override
  CupertinoFormState createState() => CupertinoFormState();
}

/// 可通过 GlobalKey 访问。submit 会先提交活动编辑器草稿，再校验并定位第一个错误。
class CupertinoFormState extends FormState {
  @override
  Widget build(BuildContext context) {
    CupertinoComponents.of(context);
    return FocusTraversalGroup(
      child: Div(
        style: .new(
          vars: {
            Tokens.formItem: FormItemThemeData(
              compact: true,
              errorStyle: .new(fontSize: 13, color: CupertinoColors.systemRed.resolveFrom(context)),
            ),
          },
        ),
        child: super.build(context),
      ),
    );
  }
}

/// 将表单行组织为整宽或内缩分组。本身不创建滚动视口，也不会隔离外层表单模型。
class CupertinoFormSection extends StatelessWidget {
  /// 整宽分组。
  const CupertinoFormSection({super.key, required this.children, this.header, this.footer, this.style})
    : _inset = false;

  /// 内缩圆角分组。
  const CupertinoFormSection.insetGrouped({super.key, required this.children, this.header, this.footer, this.style})
    : _inset = true;

  final bool _inset;

  /// 可混用表单行、输入行和自定义内容。
  final List<Widget> children;

  /// 区块名称、补充说明和额外样式。
  final Object? header, footer;
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final section = _inset ? CupertinoListSection.insetGrouped : CupertinoListSection.new;
    return FocusTraversalGroup(
      child: section(header: header, footer: footer, style: style, children: children),
    );
  }
}

/// 由标签、内容、说明和错误组成的表单行。窄屏或大字体下自动把标签移到上方。
class CupertinoFormRow extends StatelessWidget {
  /// prop 对应 CupertinoForm.model 的键。子控件没有显式 value/modelValue 时由表单接管。
  const CupertinoFormRow({
    super.key,
    required this.child,
    this.prop,
    this.prefix,
    this.helper,
    this.error,
    this.style,
    this.prefixWidth = 100,
  }) : assert(prefixWidth >= 0);

  /// 字段标识。
  final String? prop;

  /// 标签和帮助信息。
  final Object? prefix, helper;

  /// 固定错误提示，优先于校验规则产生的提示。
  final String? error;

  /// 宽屏下标签的宽度。
  final double prefixWidth;

  /// 整行样式。
  final Style? style;

  /// 一个表单字段，例如 CupertinoStepper 或 CupertinoCheckboxGroup。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(17);
    final label = prefix;
    return FormItem(
      prop: prop,
      error: error,
      growForError: true,
      style: Style(
        padding: const .symmetric(horizontal: 16, vertical: 6),
        minHeight: skin.formRowHeight,
        fontSize: 17,
      ).merge(style),
      errorStyle: .new(color: CupertinoColors.systemRed.resolveFrom(context), fontSize: 13),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final stacked = scale > 22 || bounds.maxWidth < prefixWidth + 128;
          return Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 3,
            children: [
              if (label == null)
                child
              else
                Flex(
                  direction: stacked ? .vertical : .horizontal,
                  mainAxisSize: .min,
                  crossAxisAlignment: stacked ? .stretch : .center,
                  spacing: 4,
                  children: [
                    SizedBox(
                      width: stacked ? null : prefixWidth,
                      child: Div(child: label),
                    ),
                    Expanded(flex: stacked ? 0 : 1, child: child),
                  ],
                ),
              if (helper != null)
                Div(
                  style: .new(fontSize: 13, color: CupertinoColors.secondaryLabel.resolveFrom(context)),
                  child: helper,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 内嵌单行编辑器的表单行。显式值、外部模型和表单 prop 三选一。
class CupertinoTextFormFieldRow extends StatelessWidget {
  /// 无边框输入区与分组背景融为一体，保留清除、密码、键盘动作和光标操作。
  const CupertinoTextFormFieldRow({
    super.key,
    this.prop,
    this.prefix,
    this.helper,
    this.error,
    this.prefixWidth = 100,
    this.value,
    this.modelValue,
    this.onChanged,
    this.onSubmitted,
    this.placeholder,
    this.focusNode,
    this.autofocus = false,
    this.readOnly = false,
    this.disabled = false,
    this.obscureText = false,
    this.clearable = false,
    this.clearButtonLabel = '清除',
    this.maxLength,
    this.inputConfiguration,
    this.inputFormatters,
    this.style,
    this.suffix,
  }) : assert(value == null || modelValue == null);

  /// 表单绑定字段名。
  final String? prop;

  /// 标题、帮助信息、输入尾部插槽和固定错误提示。
  final Object? prefix, helper, suffix;
  final String? error;

  /// 宽屏标题宽度。
  final double prefixWidth;

  /// 初始文本或双向绑定模型。
  final String? value;
  final ValueNotifier<String>? modelValue;

  /// 文本变更和提交时的回调。
  final ValueChanged<String>? onChanged, onSubmitted;

  /// 空文本提示和清除按钮的读屏名称。
  final String? placeholder;
  final String clearButtonLabel;

  /// 编辑器焦点、自动聚焦、只读和禁用策略。
  final FocusNode? focusNode;
  final bool autofocus, readOnly, disabled;

  /// 密码遮蔽与清空按钮。
  final bool obscureText, clearable;

  /// 字数、输入法和格式化规则。
  final int? maxLength;
  final TextInputConfiguration? inputConfiguration;
  final List<TextInputFormatter>? inputFormatters;

  /// 输入区外观。
  final Style? style;

  @override
  Widget build(BuildContext context) => CupertinoFormRow(
    prop: prop,
    prefix: prefix,
    prefixWidth: prefixWidth,
    helper: helper,
    error: error,
    child: CupertinoTextField(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      placeholder: placeholder,
      focusNode: focusNode,
      autofocus: autofocus,
      readOnly: readOnly,
      disabled: disabled,
      obscureText: obscureText,
      clearable: clearable,
      clearButtonLabel: clearButtonLabel,
      maxLength: maxLength,
      inputConfiguration: inputConfiguration,
      inputFormatters: inputFormatters,
      suffix: suffix,
      style: const Style(bgColor: .new(0x00000000), border: .all(borderWidth: 0), padding: .zero).merge(style),
    ),
  );
}
