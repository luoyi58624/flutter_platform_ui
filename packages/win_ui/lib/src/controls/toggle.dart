import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, Switch;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart' show AnimatedAlign;

import 'skin.dart';

/// Windows 复选项，标签与标记共用一个键盘、指针和辅助功能入口。
class const WinCheckbox({
  super.key,
  final Object? label,
  final bool? value,
  final ValueNotifier<bool>? modelValue,
  final ValueChanged<bool>? onChanged,

  /// 只控制半选外观，用户激活时统一请求确认选中。
  final bool indeterminate = false,
  final bool disabled = false,
  final FocusNode? focusNode,
  final Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final face = _Face(context, label);
    return Checkbox(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      indeterminate: indeterminate,
      disabled: disabled,
      focusNode: focusNode,
      style: face.root.merge(style),
      builder: (context, checked) => face.option(context, checked: checked),
    );
  }
}

/// 单选标记。默认不允许再次选中时取消，互斥值由调用方统一管理。
class const WinRadio({
  super.key,
  final Object? label,
  final bool? value,
  final ValueNotifier<bool>? modelValue,
  final ValueChanged<bool>? onChanged,
  final bool toggleable = false,
  final bool disabled = false,
  final FocusNode? focusNode,
  final Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final face = _Face(context, label);
    return Radio(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      disabled: disabled,
      focusNode: focusNode,
      toggleable: toggleable,
      style: face.root.merge(style),
      builder: (context) => face.option(context, checked: Div.of(context).isSelected, radio: true),
    );
  }
}

/// 双态开关，异步确认期间保留原位和焦点，不重复提交。
class const WinSwitch({
  super.key,
  final Object? label,
  final bool? value,
  final ValueNotifier<bool>? modelValue,

  /// 返回 Future 时，等待成功后再提交值；等待期间不可再次激活。
  final FutureOr<void> Function(bool)? onChanged,
  final bool disabled = false,
  final FocusNode? focusNode,
  final Style? style,
}) extends StatefulWidget {
  @override
  State<WinSwitch> createState() => _WinSwitchState();
}

/// 预览只影响滑块；提交、取消、异步等待、触摸纵向滚动仲裁由基础开关处理。
class _WinSwitchState extends State<WinSwitch> {
  final _drag = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final face = _Face(context, widget.label);
    return Switch(
      value: widget.value,
      modelValue: widget.modelValue,
      onChanged: widget.onChanged,
      disabled: widget.disabled,
      focusNode: widget.focusNode,
      style: face.root.merge(widget.style),
      drag: (extent: (size) => face.travel(size.width), preview: (v) => _drag.value = v),
      labelBuilder: widget.label == null ? null : (track) => face._content(track, gap: 12),
      builder: (context, loading) => face.track(context, loading, _drag),
    );
  }
}

/// 三类布尔控件只共用几何和调色；状态由基础控件在自己的 Div 内分发。
class _Face {
  _Face(BuildContext context, this.label) : skin = ControlSkin.of(context);
  final ControlSkin skin;
  final Object? label;

  Style get root => Style(
    minHeight: skin.fluent ? 32 : 24,
    widthFactor: 1,
    heightFactor: 1,
    alignment: .center,
    userSelect: .none,
    fontSize: skin.fluent ? 14 : 13,
    lineHeight: 1.3,
    color: skin.ink,
    cursor: skin.fluent ? SystemMouseCursors.basic : SystemMouseCursors.click,
    onFocusVisible: skin.focus,
    onDisabled: const Style(opacity: .5, cursor: SystemMouseCursors.forbidden),
  );

  Widget _content(Widget control, {double gap = 8}) => Row(
    mainAxisSize: .min,
    spacing: skin.fluent ? gap : 6,
    children: [
      control,
      if (label != null) Flexible(child: Div(child: label)),
    ],
  );

  Widget option(BuildContext context, {required bool? checked, bool radio = false}) {
    final host = Div.of(context);
    final active = checked != false;
    final selected = active && !radio;
    final highlight = host.hasHover || host.hasTap;
    final fluent = skin.fluent;
    final border = active || highlight && !fluent
        ? skin.accent
        : fluent
        ? (highlight ? skin.ink : Color(skin.dark ? 0xffd2d2d2 : 0xff333333))
        : Color(skin.dark ? 0xffb3b3b3 : 0xff707070);
    final Color paper;
    if (skin.aero) {
      paper = selected || highlight ? Color(skin.dark ? 0xff3b607c : 0xffd8efff) : skin.paper;
    } else {
      paper = selected
          ? skin.accent
          : fluent
          ? const Color(0x00000000)
          : skin.paper;
    }
    final bottom = Color.lerp(paper, const Color(0xff000000), host.hasTap ? .18 : .08)!;
    final ink = selected && !skin.aero ? skin.onAccent : skin.ink;
    return _content(
      Div(
        style: Style(
          width: fluent ? 20 : 13,
          height: fluent ? 20 : 13,
          alignment: .center,
          borderRadius: BorderRadius.circular(
            radio
                ? 10
                : skin.aero
                ? 2
                : 0,
          ),
          border: Border.all(borderColor: border, borderWidth: fluent ? 2 : 1),
          bgColor: host.hasTap ? bottom : paper,
          gradient: skin.aero
              ? LinearGradient(angle: 180, colors: host.hasTap ? [bottom, paper] : [paper, bottom])
              : null,
          boxShadow: skin.aero ? skin.relief(pressed: host.hasTap) : null,
        ),
        child: !active
            ? null
            : radio
            ? Div(
                style: Style(
                  width: fluent ? 8 : 7,
                  height: fluent ? 8 : 7,
                  borderRadius: BorderRadius.circular(4),
                  bgColor: fluent ? skin.ink : skin.accent,
                ),
              )
            : CustomPaint(size: Size.square(fluent ? 18 : 11), painter: _Tick(ink, checked == null)),
      ),
    );
  }

  double get _width => skin.fluent ? 44 : 40;
  double get _inset => skin.fluent ? 5 : 4;
  double get _thumb => skin.fluent
      ? 10
      : skin.aero
      ? 16
      : 14;
  double travel(double width) => width.clamp(0.0, _width) - 2 * _inset - _thumb;

  Widget track(BuildContext context, bool loading, ValueNotifier<double?> drag) {
    final state = Div.of(context);
    final on = state.isSelected;
    final aero = skin.aero, fluent = skin.fluent;
    final neutral = Color(skin.dark ? 0xffcccccc : 0xff333333);
    final off = fluent ? const Color(0x00000000) : Color(skin.dark ? 0xff525252 : 0xff767676);
    final fill = on ? skin.accent : off;
    final edge = state.hasHover
        ? skin.ink
        : aero
        ? skin.edge
        : fluent && !on
        ? neutral
        : fill;
    final duration = MediaQuery.maybeDisableAnimationsOf(context) == true
        ? Duration.zero
        : const Duration(milliseconds: 100);
    return Div(
      style: Style(
        width: _width,
        height: fluent ? 20 : 24,
        padding: EdgeInsets.symmetric(horizontal: _inset),
        bgColor: fill,
        borderRadius: BorderRadius.circular(
          aero
              ? 3
              : fluent
              ? 10
              : 12,
        ),
        border: Border.all(borderColor: edge, borderWidth: fluent ? 2 : 1),
        gradient: aero ? LinearGradient(angle: 180, colors: [fill, Color.lerp(fill, skin.paper, .4)!]) : null,
        boxShadow: aero ? skin.relief(pressed: true) : null,
        transition: duration == Duration.zero ? null : ControlSkin.transition,
        opacity: loading ? .6 : 1,
        cursor: loading ? SystemMouseCursors.progress : null,
      ),
      child: ValueListenableBuilder<double?>(
        valueListenable: drag,
        builder: (context, preview, child) => AnimatedAlign(
          alignment: AlignmentDirectional((preview ?? (on ? 1.0 : 0.0)) * 2 - 1, 0),
          duration: preview == null ? duration : Duration.zero,
          curve: Curves.easeOut,
          child: child,
        ),
        child: Div(
          style: Style(
            width: _thumb,
            height: fluent ? 10 : 14,
            bgColor: on && !aero
                ? skin.onAccent
                : fluent
                ? neutral
                : const Color(0xffffffff),
            borderRadius: BorderRadius.circular(aero ? 2 : 7),
            border: aero ? const Border.all(borderColor: Color(0xff707070)) : null,
            gradient: aero ? const LinearGradient(angle: 180, colors: [Color(0xffffffff), Color(0xffdadada)]) : null,
          ),
        ),
      ),
    );
  }
}

/// 矢量笔画不依赖特定设备字体或图标资源。
class _Tick extends CustomPainter {
  const _Tick(this.color, this.mixed);
  final Color color;
  final bool mixed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (mixed) {
      canvas.drawRect(Rect.fromLTWH(2, (size.height - 3) / 2, size.width - 4, 3), paint);
      return;
    }
    final path = Path()
      ..moveTo(size.width * .08, size.height * .50)
      ..lineTo(size.width * .36, size.height * .77)
      ..lineTo(size.width * .92, size.height * .20);
    canvas.drawPath(
      path,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width > 13 ? 1.35 : 1.7
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Tick oldDelegate) => oldDelegate.color != color || oldDelegate.mixed != mixed;
}
