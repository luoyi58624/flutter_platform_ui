import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show InputNumber, InputNumberState;
import 'package:core_widgets/cores.dart' show StopPropagation;
import 'package:core_widgets/style.dart' as core show LinearGradient, Style, CaretStyle;
import 'package:core_widgets/flutter_widgets.dart';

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
    if (!field.showButtons || _width < 38) return editable;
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
    final face = (skin, vertical, width, height, ratio, more, less, field.increaseLabel, field.decreaseLabel);
    if (_lastSteps == face) return _steps;
    _lastSteps = face;
    final style = _surface(skin, width, vertical ? height / 2 : height);
    Widget step(bool up) {
      final active = up ? more : less;
      final icon = vertical ? (up ? WinSymbol.up : WinSymbol.down) : (up ? WinSymbol.add : WinSymbol.remove);
      final rows = ratio < 1.5 ? 3 : 5;
      return WinRepeatButton(
        semanticLabel: up ? field.increaseLabel : field.decreaseLabel,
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

  /// 经典数值框的上下半键分别描边；现代加减键仍融入输入面板。
  core.Style _surface(ControlSkin skin, double width, double height) {
    final classic = skin.classic && !skin.dark;
    const clear = Color(0x00000000);
    return .new(
      options: classic ? ControlSkin.nativeEdges : null,
      width: width,
      minWidth: 0,
      minHeight: 0,
      height: height,
      padding: .zero,
      bgColor: skin.fluent ? clear : .new(skin.dark ? 0xff393939 : 0xffeeeeee),
      border: .all(borderColor: classic ? const .new(0xffacacac) : clear),
      borderRadius: .zero,
      gradient: classic ? const core.LinearGradient(angle: 180, colors: [.new(0xfff0f0f0), .new(0xffe5e5e5)]) : null,
      onHover: classic
          ? const .new(
              border: .all(borderColor: .new(0xff7eb4ea)),
              gradient: core.LinearGradient(angle: 180, colors: [.new(0xffebf4fc), .new(0xffddedfc)]),
            )
          : .new(
              bgColor: .new(skin.dark ? 0xff525252 : 0xffdddddd),
              border: const .all(borderColor: clear),
            ),
      onTap: classic
          ? const .new(
              border: .all(borderColor: .new(0xff569de5)),
              gradient: core.LinearGradient(angle: 180, colors: [.new(0xffdaebfc), .new(0xffc5e1fc)]),
            )
          : .new(bgColor: .new(skin.dark ? 0xff626262 : 0xffbfbfbf)),
      onDisabled: classic
          ? const .new(
              border: .all(borderColor: .new(0xffd9d9d9)),
              gradient: core.LinearGradient(angle: 180, colors: [.new(0xffefefef), .new(0xffefefef)]),
            )
          : null,
    );
  }
}

/// 桌面步进键的实心小三角只有 3 或 5 行物理像素，避免缩放空心图标时出现灰边。
class _SpinArrow extends CustomPainter {
  const _SpinArrow(this.up, this.rows, this.color);

  final bool up;
  final int rows;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pixel = size.height / rows;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var i = 0; i < rows; i++) {
      final y = up ? i : rows - i - 1;
      canvas.drawRect(.fromLTWH((rows - i - 1) * pixel, y * pixel, (2 * i + 1) * pixel, pixel), paint);
    }
  }

  @override
  bool shouldRepaint(_SpinArrow old) => up != old.up || rows != old.rows || color != old.color;
}
