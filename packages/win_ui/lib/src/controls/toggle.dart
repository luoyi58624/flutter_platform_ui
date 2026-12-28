import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, RadioGroup, SelectOption, Switch;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart' show Align, AnimatedAlign;

import 'skin.dart';
import 'tabs.dart' show WinScrollStrip;

part 'radio_buttons.dart';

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
  _TrackState? _last;
  late Widget _track;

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
      labelBuilder: widget.label == null ? null : (track) => face._content(track, gap: face.skin.fluent ? 12 : 6),
      builder: (context, loading) {
        final host = Div.of(context);
        final disabled = host.isDisabled;
        final enabled = !loading && !disabled;
        final state = (
          skin: face.skin,
          on: host.isSelected,
          loading: loading,
          disabled: disabled,
          down: enabled && host.hasTap,
          hover: enabled && host.hasHover,
          motion: !face.skin.contrast && MediaQuery.maybeDisableAnimationsOf(context) != true,
        );
        // 父级刷新、文案和外层样式变更不重建滑块动画。拖动预览由自己的监听器逐帧更新。
        if (_last != state) {
          _last = state;
          _track = face.track(state, _drag);
        }
        return _track;
      },
    );
  }
}

typedef _TrackState = ({ControlSkin skin, bool on, bool loading, bool disabled, bool down, bool hover, bool motion});

/// 三类布尔控件只共用几何和调色；状态由基础控件在自己的 Div 内分发。
class _Face {
  _Face(BuildContext context, this.label)
    : skin = ControlSkin.of(context),
      dpi = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
  final ControlSkin skin;
  final Object? label;
  final double dpi;

  static final _roots = Expando<Style>();

  // 不把标签、焦点或用户样式放入共享外观。实例样式由外层控件最后合并。
  Style get root => _roots[skin] ??= .new(
    minHeight: skin.controlHeight,
    widthFactor: 1,
    heightFactor: 1,
    alignment: .center,
    userSelect: .none,
    fontFamily: skin.controlFamily,
    fontSize: skin.controlFontSize,
    lineHeight: 1.3,
    color: skin.controlInk,
    cursor: SystemMouseCursors.basic,
    onFocusVisible: skin.focus,
    onDisabled: skin.aero && !skin.contrast
        ? const .new(opacity: .5)
        : .new(color: skin.disabledInk, iconColor: skin.disabledInk),
  );

  // 悬停、按下只更新标记。业务标签不订阅这两种状态。
  late final _caption = Flexible(
    child: Div(
      // 中文小字号的字面比按钮字心低一物理像素。只校正默认字符串，不挪动自定义组件。
      style: skin.classic && label is String
          ? dpi < 1.5
                ? const .new(padding: .only(bottom: 2))
                : const .new(padding: .only(bottom: 1))
          : null,
      child: label,
    ),
  );

  Widget _content(Widget control, {double? gap}) => label == null
      ? control
      : Row(mainAxisSize: .min, spacing: gap ?? (skin.fluent ? 8 : 6), children: [control, _caption]);

  Widget option(BuildContext context, {required bool? checked, bool radio = false}) {
    final host = Div.of(context);
    final disabled = host.isDisabled;
    final down = !disabled && host.hasTap;
    final hot = !disabled && !down && host.hasHover;
    if (skin.classic) {
      final large = dpi >= 1.5;
      // Win10 在 144 DPI 切到第二档图案。超过 200% 不再缩小逻辑尺寸，避免高倍率下难以辨认。
      final scale = dpi.clamp(1.0, 2.0);
      final side = (large ? 20 : 13) / scale;
      final edge = disabled
          ? Color(skin.dark ? 0xff666666 : 0xffcccccc)
          : down
          ? skin.downEdge
          : hot
          ? skin.hotEdge
          : Color(skin.dark ? 0xffdddddd : 0xff333333);
      return _content(
        CustomPaint(
          // 偶数高的命中行居中奇数图案时，余下的一像素留在下方，圆边不落在半像素上。
          size: .new(side, large ? side : 14 / scale),
          painter: _ClassicMark(
            checked,
            radio,
            large,
            edge,
            down ? skin.downFill : skin.paper,
            disabled && !skin.dark && checked == true && !radio ? const .new(0xffbcbcbc) : edge,
          ),
        ),
        gap: (3.5 * dpi).floor() / dpi,
      );
    }
    final active = checked != false;
    final selected = active && !radio;
    final fluent = skin.fluent;
    final aero = skin.aero && !skin.contrast;
    final neutral = skin.contrast ? skin.ink : Color(skin.dark ? 0xffd2d2d2 : 0xff333333);
    final Color border;
    if (disabled && !aero) {
      border = skin.muted;
    } else if (down && !aero || hot && fluent) {
      border = skin.ink;
    } else if (active || hot || down) {
      border = skin.stroke;
    } else {
      border = aero ? Color(skin.dark ? 0xffb3b3b3 : 0xff707070) : neutral;
    }
    final Color paper;
    if (aero) {
      paper = selected || hot || down ? Color(skin.dark ? 0xff3b607c : 0xffd8efff) : skin.paper;
    } else if (disabled) {
      paper = selected ? skin.muted : skin.paper;
    } else {
      paper = down
          ? skin.ink
          : selected
          ? skin.accent
          : const Color(0x00000000);
    }
    final bottom = aero ? Color.lerp(paper, const Color(0xff000000), down ? .18 : .08)! : paper;
    final ink = disabled || down ? skin.paper : skin.onAccent;
    return _content(
      Div(
        style: .new(
          width: fluent ? 20 : 13,
          height: fluent ? 20 : 13,
          alignment: .center,
          borderRadius: .circular(
            radio
                ? 10
                : aero
                ? 2
                : 0,
          ),
          border: .all(borderColor: border, borderWidth: fluent || skin.contrast ? 2 : 1),
          bgColor: down ? bottom : paper,
          gradient: aero ? LinearGradient(angle: 180, colors: down ? [bottom, paper] : [paper, bottom]) : null,
          boxShadow: aero ? skin.relief(pressed: down) : null,
        ),
        child: !active
            ? null
            : radio
            ? Div(
                style: .new(
                  width: fluent ? 8 : 7,
                  height: fluent ? 8 : 7,
                  borderRadius: .circular(4),
                  bgColor: aero
                      ? skin.accent
                      : disabled
                      ? skin.muted
                      : down
                      ? skin.paper
                      : skin.ink,
                ),
              )
            : CustomPaint(size: .square(fluent ? 18 : 11), painter: _Tick(aero ? skin.ink : ink, checked == null)),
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

  Widget track(_TrackState state, ValueNotifier<double?> drag) {
    final on = state.on;
    final aero = skin.aero && !skin.contrast;
    final neutral = skin.contrast || state.hover ? skin.ink : Color(skin.dark ? 0xffcccccc : 0xff333333);
    final Color fill, edge, knob;
    if (aero) {
      fill = on ? skin.accent : Color(skin.dark ? 0xff525252 : 0xff767676);
      edge = state.hover ? skin.ink : skin.edge;
      knob = const .new(0xffffffff);
    } else if (state.disabled) {
      edge = skin.muted;
      fill = on ? edge : const .new(0x00000000);
      knob = on ? skin.paper : edge;
    } else if (state.down) {
      fill = edge = skin.ink;
      knob = skin.paper;
    } else if (on) {
      fill = skin.contrast ? skin.stroke : skin.accent;
      edge = state.hover || skin.contrast ? skin.ink : skin.stroke;
      knob = skin.contrast ? skin.foregroundFor(fill) : skin.onAccent;
    } else {
      edge = knob = neutral;
      fill = const .new(0x00000000);
    }

    return Div(
      style: .new(
        width: _width,
        height: skin.fluent
            ? 20
            : aero
            ? 24
            : 22,
        padding: .symmetric(horizontal: _inset),
        bgColor: fill,
        borderRadius: .circular(aero ? 3 : 11),
        border: .all(borderColor: edge, borderWidth: aero ? 1 : 2),
        gradient: aero ? LinearGradient(angle: 180, colors: [fill, Color.lerp(fill, skin.paper, .4)!]) : null,
        boxShadow: aero ? skin.relief(pressed: true) : null,
        transition: state.motion ? ControlSkin.transition : null,
        opacity: state.loading && !skin.contrast ? .6 : 1,
        cursor: state.loading ? SystemMouseCursors.progress : null,
      ),
      child: ValueListenableBuilder<double?>(
        valueListenable: drag,
        builder: (context, preview, child) {
          final direction = AlignmentDirectional((preview ?? (on ? 1.0 : 0.0)) * 2 - 1, 0);
          if (!state.motion) return Align(alignment: direction, child: child);
          return AnimatedAlign(
            alignment: direction,
            duration: preview == null ? const .new(milliseconds: 100) : Duration.zero,
            curve: Curves.easeOut,
            child: child,
          );
        },
        child: Div(
          style: .new(
            width: _thumb,
            height: skin.fluent ? 10 : 14,
            bgColor: knob,
            borderRadius: .circular(aero ? 2 : 7),
            border: aero ? const .all(borderColor: .new(0xff707070)) : null,
            gradient: aero ? const LinearGradient(angle: 180, colors: [.new(0xffffffff), .new(0xffdadada)]) : null,
          ),
        ),
      ),
    );
  }
}

/// 同一画布绘制边框和内部标记，切换选中状态不再增删用于勾、圆点的子渲染对象。
class _ClassicMark extends CustomPainter {
  const _ClassicMark(this.checked, this.radio, this.large, this.edge, this.paper, this.ink);

  final bool? checked;
  final bool radio, large;
  final Color edge, paper, ink;

  // 两档勾线的转角和端点都落在原生图案内部，不能用线性缩放把 13 等比放大到 20。
  static final _smallTick = Path()
    ..moveTo(1.8, 6.2)
    ..lineTo(5, 9.4)
    ..lineTo(11.2, 3.2);
  static final _largeTick = Path()
    ..moveTo(3.1, 9.85)
    ..lineTo(8, 14.75)
    ..lineTo(17.05, 5.7);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final side = large ? 20.0 : 13.0;
    final center = Offset(side / 2, side / 2);
    final paint = Paint()..color = paper;
    canvas.save();
    canvas.scale(size.width / side, size.height / (large ? side : 14));
    if (radio) {
      canvas.drawCircle(center, side / 2, paint);
      canvas.drawCircle(
        center,
        (side - 1) / 2,
        paint
          ..color = edge
          ..style = .stroke
          ..strokeWidth = 1,
      );
      if (checked == true) {
        canvas.drawCircle(
          center,
          large ? 5 : 3.5,
          paint
            ..color = ink
            ..style = .fill,
        );
      }
    } else {
      final rect = Rect.fromLTWH(0, 0, side, side);
      canvas.drawRect(
        rect,
        paint
          ..isAntiAlias = false
          ..color = edge,
      );
      canvas.drawRect(rect.deflate(1), paint..color = paper);
      if (checked == null) {
        canvas.drawRect(rect.deflate(large ? 5 : 3), paint..color = ink);
      } else if (checked == true) {
        canvas.drawPath(
          large ? _largeTick : _smallTick,
          paint
            ..isAntiAlias = true
            ..color = ink
            ..style = .stroke
            ..strokeWidth = large ? 2 : 1.4
            ..strokeJoin = .round,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClassicMark old) =>
      old.checked != checked ||
      old.radio != radio ||
      old.large != large ||
      old.edge != edge ||
      old.paper != paper ||
      old.ink != ink;
}

/// 设置页与 Aero 的矢量笔画不依赖特定设备字体或图标资源。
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
