import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show FormItem, InputNumberState, InputThemeData, Tokens;
import 'package:core_widgets/cores.dart' show StopPropagation, StyleContext;
import 'package:core_widgets/style.dart' as core show LinearGradient, Style, CaretStyle;
import 'package:core_widgets/flutter_widgets.dart';

import '../input/index.dart' show WinInputThemeData;
import '../input_frame/index.dart';
import '../../basic/repeat_button/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'win7.dart';
part 'win10.dart';

/// 现代外观横排加减号，桌面紧凑外观纵排箭头。草稿与校验由数字框维护。
class WinInputNumberState extends InputNumberState {
  late WinInputThemeData _input;
  bool get _showButtons => _input.showButtons != false;
  InputFrame? _frame;
  double _width = 0;
  Record? _lastSteps;
  late Widget _steps;

  @override
  core.Style? get style => _frame?.frame ?? super.style;
  @override
  core.CaretStyle get defaultCaretStyle => super.defaultCaretStyle.merge(_frame?.caret);
  @override
  core.Style? get placeholderStyle => core.Style(color: _frame?.hint).merge(super.placeholderStyle);

  @override
  Widget build(BuildContext context) {
    _input = const WinInputThemeData()
        .merge(StyleContext(context).getVar<InputThemeData>(Tokens.input))
        .merge(widget.themeData);
    _frame = InputFrame(
      context,
      _input.style?.merge(fieldStyle) ?? fieldStyle,
      error: _input.error == true || (FormItem.maybeOf(context)?.error ?? formError)?.isNotEmpty == true,
      readOnly: readOnly,
      buttons: _showButtons,
    );
    return LayoutBuilder(
      builder: (context, box) {
        _width = _frame!.width(box);
        return buildWithTheme(context, _input);
      },
    );
  }

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    if (!_showButtons || _width < 38) return editable;
    final skin = ControlSkin.of(context);
    // PrintDlgW 的经典份数框只有 38–48 逻辑像素；保留双位数字和完整的窄箭头。
    final font = skin.controlFontSize;
    final scaled = MediaQuery.textScalerOf(context).scale(font);
    if (_width < 56 && (!skin.classic || scaled > font * 1.01)) return editable;
    final vertical = !skin.fluent || _width < 106;
    final width = skin.classic
        ? 16.0
        : vertical
        ? math.min(18.0, _width * .25)
        : 28.0;
    final height = scaled * (20 / font) + (skin.fluent ? 6 : 2);
    final ratio = skin.classic ? MediaQuery.devicePixelRatioOf(context) : 1.0;
    return Row(
      children: [
        Expanded(child: editable),
        TapRegion(
          groupId: tapRegionGroup,
          child: ExcludeFocus(
            child: StopPropagation(
              child: ListenableBuilder(
                listenable: editingValue,
                builder: (_, _) => _buttons(skin, vertical, width, height, ratio),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 编辑缓冲区的选区变化不影响按钮。跨过上下限、进入组字、换肤或调整尺寸时才更新。
  /// 按压计时仍由同一个 WinRepeatButton 的 State 管理，不在这里截获鼠标或键盘事件。
  Widget _buttons(ControlSkin skin, bool vertical, double width, double height, double ratio) {
    final enabled = !disabled && !readOnly && !isComposing;
    final more = enabled && canIncrease;
    final less = enabled && canDecrease;
    final face = (skin, vertical, width, height, ratio, more, less, _input.increaseLabel, _input.decreaseLabel);
    if (_lastSteps == face) return _steps;
    _lastSteps = face;
    final style = _surface(skin, width, vertical ? height / 2 : height);
    Widget step(bool up) {
      final active = up ? more : less;
      final icon = vertical ? (up ? WinSymbol.up : WinSymbol.down) : (up ? WinSymbol.add : WinSymbol.remove);
      final rows = ratio < 1.5 ? 3 : 5;
      return WinRepeatButton(
        semanticLabel: up ? _input.increaseLabel ?? '增加' : _input.decreaseLabel ?? '减少',
        onPressed: active ? () => stepBy(up ? 1 : -1, selectText: true) : null,
        style: style,
        child: skin.classic
            ? CustomPaint(
                size: .new((rows * 2 - 1) / ratio, rows / ratio),
                painter: _SpinArrow(up, rows, active ? skin.controlInk : skin.disabledInk),
              )
            : WinIcon(icon, size: vertical ? 9 : 13, color: active ? skin.ink : skin.muted),
      );
    }

    // 横排为「− / +」，竖排为「↑ / ↓」，换向必须结束原位置上尚未松开的连发。
    return _steps = Flex(
      key: ValueKey(vertical),
      direction: vertical ? .vertical : .horizontal,
      mainAxisSize: .min,
      children: [step(vertical), step(!vertical)],
    );
  }

  core.Style _surface(ControlSkin skin, double width, double height) =>
      (skin.aero ? skin._win7Steps : skin._win10Steps).copyWith(width: width, height: height);
}

extension on ControlSkin {
  // 现代与暗色输入框同样使用无凸边的步进键。
  core.Style _plainSteps(Color fill) => .new(
    minWidth: 0,
    minHeight: 0,
    padding: .zero,
    bgColor: fill,
    border: const .all(borderColor: .new(0x00000000)),
    borderRadius: .zero,
    onHover: .new(
      bgColor: .new(dark ? 0xff525252 : 0xffdddddd),
      border: const .all(borderColor: .new(0x00000000)),
    ),
    onTap: .new(bgColor: .new(dark ? 0xff626262 : 0xffbfbfbf)),
  );
}
