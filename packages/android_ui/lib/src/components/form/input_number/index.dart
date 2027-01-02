import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show InputNumberState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../input/index.dart' show AndroidInputThemeData, InputAppearance;

/// 步进按钮与编辑器共享一处焦点，合并与校验沿用数字框本身的值通道。
class AndroidInputNumberState extends InputNumberState {
  late AndroidInputThemeData _input;
  bool get _controls => _input.controls != false;
  late double _buttonWidth;

  @override
  EdgeInsets resolveContentPadding(EdgeInsets padding) => _controls ? padding.copyWith(left: 0, right: 0) : padding;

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
    _input = InputAppearance.of(context, widget.themeData);
    final block = _input.block == true;
    final invalid = InputAppearance.hasError(context, formError);
    final local = Style(
      width: block && constraints.hasBoundedWidth ? '100%' : 144,
      textAlign: .center,
    ).merge(Div.of(context).getStyle(Tokens.inputNumber)).merge(widget.style);
    final appearance = _input.resolve(
      context,
      style: local,
      compactByDefault: !block,
      error: invalid,
      disabled: disabled,
    );
    if (_controls) {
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
    if (!_controls) return editable;
    // 组字边界需要刷新步进按钮，但不需要读取整份 TextEditingValue。
    return ListenableBuilder(
      listenable: editingValue,
      child: editable,
      builder: (context, editor) => Row(
        children: [
          _step(false),
          Expanded(child: editor!),
          _step(true),
        ],
      ),
    );
  }

  Widget _step(bool increase) => (theme! as AndroidInputThemeData).action(
    tapRegionGroup,
    _buttonWidth,
    increase ? '增加' : '减少',
    increase ? Icons.add : Icons.remove,
    (increase ? canIncrease : canDecrease) ? () => stepBy(increase ? 1 : -1, selectText: true) : null,
    color: theme!.caretStyle!.color,
  );
}
