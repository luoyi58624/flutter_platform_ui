import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, RadioGroup, SelectOption, Switch;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';
import '../../navigation/tabs/index.dart' show WinScrollStrip;

part 'radio_buttons.dart';

part 'win7.dart';
part 'win10.dart';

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
    if (skin.classic) return _nativeOption(checked, radio, disabled, down, hot);
    final mark = skin.aero && !skin.contrast
        ? _win7Option(checked, radio, down, hot)
        : _win10Option(checked, radio, disabled, down, hot);
    return _content(mark);
  }

  // 同一标记槽复用单选圆点、半选和勾选的布局。
  Widget _mark(bool? checked, bool radio, Style style, Color dot, Color ink) {
    final fluent = skin.fluent;
    return Div(
      style: style,
      child: checked == false
          ? null
          : radio
          ? Div(
              style: .new(width: fluent ? 8 : 7, height: fluent ? 8 : 7, borderRadius: .circular(4), bgColor: dot),
            )
          : CustomPaint(size: .square(fluent ? 18 : 11), painter: _Tick(ink, checked == null)),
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
    final face = skin.aero && !skin.contrast ? _win7Switch(state) : _win10Switch(state);
    return Div(
      style: face.track,
      child: ValueListenableBuilder<double?>(
        valueListenable: drag,
        builder: (context, preview, child) {
          final direction = AlignmentDirectional((preview ?? (on ? 1.0 : 0.0)) * 2 - 1, 0);
          // 手指操作时逐帧跟随，离手后才过渡到开关端点。
          return Div(
            style: .new(
              alignment: direction.resolve(Directionality.of(context)),
              transition: state.motion && preview == null
                  ? const [.field(.alignment, .new(milliseconds: 100), Curves.easeOut)]
                  : null,
            ),
            child: child,
          );
        },
        child: Div(style: face.thumb),
      ),
    );
  }
}

typedef _SwitchFace = ({Style track, Style thumb});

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
