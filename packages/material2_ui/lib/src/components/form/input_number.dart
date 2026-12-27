import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show InputNumber, InputNumberState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../theme.dart';
import '../basic/icon_button.dart';
import 'input_appearance.dart';

/// Material 2 数字输入框，直接继承基础数值、草稿、精度、步进和表单协议。
class M2InputNumber extends InputNumber {
  const M2InputNumber({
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
    super.scrollController,
    super.unit,
    super.step,
    super.stepStrictly,
    super.min,
    super.max,
    super.precision,
    this.themeData,
    this.controls = true,
    this.error = false,
  });

  /// 与普通输入框共用填充/描边主题。
  final M2InputThemeData? themeData;

  /// 是否显示两侧的独立增减按钮；隐藏不影响键盘步进。
  final bool controls;

  /// 显式错误描边；表单的外部或校验错误也会自动参与。
  final bool error;

  @override
  InputNumberState createState() => _M2InputNumberState();
}

/// 只组合输入外观和步进按钮，数值解析与边界判断始终使用基础状态。
class _M2InputNumberState extends InputNumberState {
  M2InputNumber get input => widget as M2InputNumber;
  InputAppearance? _appearance;
  double _buttonWidth = 48;

  @override
  Style? get style => _appearance?.field ?? super.style;

  @override
  Style? get placeholderStyle => _appearance?.placeholder.merge(super.placeholderStyle) ?? super.placeholderStyle;

  @override
  CaretStyle? get caretStyle => _appearance?.caret.merge(super.caretStyle) ?? super.caretStyle;

  @override
  EdgeInsets resolveContentPadding(EdgeInsets padding) =>
      input.controls ? padding.copyWith(left: 0, right: 0) : padding;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final invalid = input.error || InputAppearance.hasError(context, formError);
    final local = Style(
      width: 184,
      textAlign: .center,
    ).merge(Div.of(context).getVar<Style>(M2InputNumber)).merge(input.style);
    _appearance = InputAppearance.resolve(
      context,
      style: local,
      themeData: input.themeData,
      error: invalid,
      disabled: disabled,
    );
    if (!input.controls) return super.build(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
        _buttonWidth = InputAppearance.actionWidth(
          _appearance!.availableWidth(constraints, Directionality.of(context)),
          count: 2,
          compact: _appearance!.compact,
          reserve: scaler.scale(56),
        );
        return super.build(context);
      },
    );
  });

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    if (!input.controls) return editable;
    return ValueListenableBuilder(
      valueListenable: editingValue,
      child: editable,
      builder: (context, _, editor) => Row(
        children: [
          _step(false, _buttonWidth),
          Expanded(child: editor!),
          _step(true, _buttonWidth),
        ],
      ),
    );
  }

  /// 保持编辑焦点；按钮不向正文重复派发点击，到达边界后沿用基础 canIncrease/canDecrease 门禁。
  Widget _step(bool increase, double width) => TapRegion(
    groupId: tapRegionGroup,
    child: Div(
      event: Event(onTapDown: (event) => event.stopPropagation(), onTap: (event) => event.stopPropagation()),
      child: M2IconButton(
        icon: increase ? Icons.add : Icons.remove,
        tooltip: increase ? '增加' : '减少',
        disabled: increase ? !canIncrease : !canDecrease,
        style: Style(
          width: width,
          height: width,
          iconSize: _appearance!.field.iconSize,
          iconColor: _appearance!.caret.color,
        ),
        onTap: (_) => stepBy(increase ? 1 : -1, selectText: true),
      ),
    ),
  );
}
