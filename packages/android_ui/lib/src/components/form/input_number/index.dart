import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show InputNumber, InputNumberState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../input/index.dart' show InputAppearance;

part 'm2.dart';
part 'm3.dart';

/// Material 数字输入框，直接继承基础数值、草稿、精度、步进和表单协议。
class AndroidInputNumber extends InputNumber {
  const AndroidInputNumber({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.focusNode,
    super.readOnly,
    super.autofocus,
    super.tapRegionGroupId,
    super.disabled,
    super.onTapDown,
    super.onPressed,
    super.onDoubleTap,
    super.onLongPress,
    super.onFocus,
    super.onBlur,
    super.onKeyEvent,
    super.onAction,
    super.placeholder,
    super.inputConfiguration,
    super.style,
    super.placeholderStyle,
    super.caretStyle,
    super.unit,
    super.step,
    super.stepStrictly,
    super.min,
    super.max,
    super.precision,
    super.themeData,
    this.block = false,
    this.controls = true,
    this.error = false,
  });

  /// 默认宽 144，与普通按钮同高。设为 true 时占满可用宽度，采用块级按钮高度。
  /// 宽度不足时自动收窄；显式样式和输入框密度优先。
  final bool block;

  /// 是否显示两侧的独立增减按钮；隐藏不影响键盘步进。
  final bool controls;

  /// 显式错误描边；表单的外部或校验错误也会自动参与。
  final bool error;

  @override
  InputNumberState createState() => _AndroidInputNumberState();
}

/// 只组合输入外观和步进按钮，数值解析与边界判断始终使用基础状态。
class _AndroidInputNumberState extends InputNumberState {
  AndroidInputNumber get input => widget as AndroidInputNumber;
  late double _buttonWidth;

  @override
  EdgeInsets resolveContentPadding(EdgeInsets padding) =>
      input.controls ? padding.copyWith(left: 0, right: 0) : padding;

  // 表单会强制子项撑满整行。只让定位层承接紧约束，输入框和点击区域按实际宽度布局。
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
      widthFactor: 1,
      heightFactor: 1,
    ),
    child: LayoutBuilder(builder: _buildField),
  );

  /// 两端各 36，中间预留 72。行内没有有限宽度时，块级也退回这个尺寸。
  Widget _buildField(BuildContext context, BoxConstraints constraints) {
    final invalid = input.error || InputAppearance.hasError(context, formError);
    final local = Style(
      width: input.block && constraints.hasBoundedWidth ? '100%' : 144,
      textAlign: .center,
    ).merge(Div.of(context).getStyle(Tokens.inputNumber)).merge(input.style);
    final appearance = InputAppearance.resolve(
      context,
      style: local,
      themeData: input.themeData,
      compactByDefault: !input.block,
      error: invalid,
      disabled: disabled,
    );
    if (input.controls) {
      final scaler = MediaQuery.maybeTextScalerOf(context) ?? .noScaling;
      _buttonWidth = InputAppearance.actionWidth(
        appearance.availableWidth(constraints, Directionality.of(context)),
        count: 2,
        compact: appearance.compact!,
        reserve: scaler.scale(56),
      );
    }
    return buildWithTheme(context, appearance);
  }

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    if (!input.controls) return editable;
    return ValueListenableBuilder(
      valueListenable: editingValue,
      child: editable,
      builder: (context, _, editor) => Row(
        children: [
          _step(theme!, false, _buttonWidth),
          Expanded(child: editor!),
          _step(theme!, true, _buttonWidth),
        ],
      ),
    );
  }

  Widget _step(InputThemeData appearance, bool increase, double width) => appearance.action(
    tapRegionGroup,
    width,
    increase ? '增加' : '减少',
    increase ? Icons.add : Icons.remove,
    (increase ? canIncrease : canDecrease) ? () => stepBy(increase ? 1 : -1, selectText: true) : null,
    color: appearance.caretStyle!.color,
  );
}
