import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show InputNumber, InputNumberState;
import 'package:core_widgets/cores.dart' show StopPropagation;
import 'package:core_widgets/style.dart' as core show Border, Style, CaretStyle;
import 'package:flutter/widgets.dart';

import 'input_frame.dart';
import 'repeat_button.dart';
import 'skin.dart';
import 'symbol.dart';

/// 数值编辑器。数字解析、方向键、精度、小数草稿与约束全部交给基础数字框。
///
/// 可空值使用 [ValueNotifier<num?>]；编辑中允许短暂越界，失焦或步进时才按限制规整。
/// 现代外观下横排减号、加号，紧凑桌面外观下纵排箭头。
class WinNumberBox extends InputNumber {
  const WinNumberBox({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.step,
    super.stepStrictly,
    super.precision,
    super.unit,
    super.focusNode,
    super.autofocus,
    super.disabled,
    super.readOnly,
    super.onFocus,
    super.onBlur,
    super.onAction,
    super.onKeyEvent,
    super.placeholder,
    super.style,
    super.placeholderStyle,
    super.caretStyle,
    this.showButtons = true,
    this.error = false,
    this.increaseLabel = '增加',
    this.decreaseLabel = '减少',
  });

  /// 不隐藏方向键支持。宽度不足时也会优先为文字保留空间。
  final bool showButtons;
  final bool error;
  final String increaseLabel, decreaseLabel;

  @override
  InputNumberState createState() => _NumberState();
}

class _NumberState extends InputNumberState {
  WinNumberBox get field => widget as WinNumberBox;
  InputFrame? _frame;
  double _width = 0;
  @override
  core.Style? get style => _frame?.frame ?? super.style;
  @override
  core.CaretStyle get defaultCaretStyle => super.defaultCaretStyle.merge(_frame?.caret);
  @override
  core.Style? get placeholderStyle => core.Style(color: _frame?.hint).merge(super.placeholderStyle);

  @override
  Widget build(BuildContext context) {
    _frame = InputFrame(
      context,
      field.style,
      error: field.error || formError?.isNotEmpty == true,
      readOnly: readOnly,
      buttons: field.showButtons,
    );
    return LayoutBuilder(
      builder: (context, box) {
        _width = _frame!.width(box);
        return super.build(context);
      },
    );
  }

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    final skin = ControlSkin.of(context);
    final modern = skin.fluent;
    final vertical = !modern || _width < 106;
    final width = vertical ? math.min(18.0, _width * .25) : 28.0;
    if (!field.showButtons || _width < 56) return editable;
    final height =
        MediaQuery.textScalerOf(context).scale(modern ? 14 : 13) * 20 / (modern ? 14 : 13) + (modern ? 6 : 2);
    Widget step(bool up) {
      final enabled = !disabled && !readOnly && !isComposing && (up ? canIncrease : canDecrease);
      final icon = vertical ? (up ? WinSymbol.up : WinSymbol.down) : (up ? WinSymbol.add : WinSymbol.remove);
      return WinRepeatButton(
        semanticLabel: up ? field.increaseLabel : field.decreaseLabel,
        onPressed: enabled ? () => stepBy(up ? 1 : -1, selectText: true) : null,
        style: core.Style(
          width: width,
          minWidth: 0,
          minHeight: 0,
          height: vertical ? height / 2 : height,
          padding: EdgeInsets.zero,
          bgColor: modern ? const Color(0x00000000) : Color(skin.dark ? 0xff393939 : 0xffeeeeee),
          border: const core.Border.all(borderColor: Color(0x00000000)),
          borderRadius: BorderRadius.zero,
          onHover: core.Style(
            bgColor: Color(skin.dark ? 0xff525252 : 0xffdddddd),
            border: const core.Border.all(borderColor: Color(0x00000000)),
          ),
          onTap: core.Style(bgColor: Color(skin.dark ? 0xff626262 : 0xffbfbfbf)),
        ),
        child: WinIcon(icon, size: vertical ? 9 : 13, color: enabled ? skin.ink : skin.muted),
      );
    }

    return Row(
      children: [
        Expanded(child: editable),
        TapRegion(
          groupId: tapRegionGroup,
          child: ExcludeFocus(
            child: StopPropagation(
              child: ValueListenableBuilder(
                valueListenable: editingValue,
                builder: (context, _, _) => vertical
                    ? Column(mainAxisSize: MainAxisSize.min, children: [step(true), step(false)])
                    : Row(mainAxisSize: MainAxisSize.min, children: [step(false), step(true)]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
