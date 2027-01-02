import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, FormModelValueMixin, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin;

import '../../skin/glass.dart';
import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

typedef _StepperSkin = ({Style rail, Style pressed});

/// 成对的减、加按钮。轻点或用键盘单步调整，长按连发，可在两侧之间滑动。
///
/// value 或 modelValue 为空时读取所在表单，否则从 min 起步。
class const IosStepper({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 闭区间端点和每步增量。
  final double min = 0,
  final double max = 100,
  final double step = 1,

  /// 到达端点时是否回到另一端，以及是否允许长按连发。
  final bool wraps = false,
  final bool autorepeat = true,

  /// 禁用两侧操作。
  final bool disabled = false,

  /// 减少和增加的读屏文案。
  final String decreaseLabel = '减少',
  final String increaseLabel = '增加',
}) extends ModelValue<double> {
  this
    : assert(min > double.negativeInfinity && max < double.infinity && min <= max),
      assert(step > 0 && step < double.infinity);

  @override
  State<IosStepper> createState() => _StepperState();
}

class _StepperState extends State<IosStepper>
    with ModelValueMixin<IosStepper, double>, FormModelValueMixin<IosStepper, double>, GlassSurface {
  Timer? _repeat;
  int _side = 0;
  // 只有自己刚写入的值才可继续连发，外部重置、回填时结束这次按压。
  double? _expected;
  bool _consumeTap = false;

  @override
  double get defaultValue => widget.min;

  @override
  double? coerceFormValue(Object? raw) => raw is num ? raw.toDouble() : null;

  @override
  bool get needsLens => !widget.disabled;

  double? _next(int direction) {
    if (!mounted || widget.disabled || widget.max <= widget.min) return null;
    final current = value.clamp(widget.min, widget.max);
    if (widget.wraps && direction < 0 && current <= widget.min) return widget.max;
    if (widget.wraps && direction > 0 && current >= widget.max) return widget.min;
    // 按当前值和步长的小数位消除累加尾差；限定有效数字会把大整数的个位一起抹掉。
    int decimals(double n) {
      final parts = n.toString().split('e');
      final fraction = parts.first.split('.').elementAtOrNull(1)?.length ?? 0;
      return fraction - (parts.length == 1 ? 0 : int.parse(parts.last));
    }

    final raw = current + direction * widget.step;
    final digits = math.max(decimals(current), decimals(widget.step));
    final next = (digits > 0 && digits <= 20 ? double.parse(raw.toStringAsFixed(digits)) : raw).clamp(
      widget.min,
      widget.max,
    );
    return next == value ? null : next;
  }

  /// TouchAction 负责命中、取消和松手激活；这里只在保持按住同一半边时安排连发。
  /// 跨侧重新计时，移出控件即停。松手后不额外多走一步。
  void _track(Offset? position) {
    if (position == null) {
      _stop();
      _consumeTap |= _expected != null && _expected != value;
      _expected = null;
      scheduleMicrotask(() => _consumeTap = false);
      return;
    }
    if (_expected == null && _consumeTap) return;
    _expected ??= value;
    if (!widget.autorepeat || widget.disabled || _expected != value) return;
    final box = context.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(position);
    final rtl = Directionality.of(context) == .rtl;
    final side = !box.size.contains(local) ? 0 : ((local.dx < box.size.width / 2) != rtl ? -1 : 1);
    if (side == _side) return;
    _stop();
    if (side == 0 || _next(side) == null) return;
    _side = side;
    _repeat = .new(const .new(milliseconds: 450), _tick);
  }

  void _tick() {
    _consumeTap = true;
    final next = _next(_side);
    if (next == null || value != _expected || formBound && !hasCurrentFormValue) return _stop();
    _expected = next;
    _repeat = .new(const .new(milliseconds: 110), _tick);
    setValue(next);
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
    _side = 0;
  }

  @override
  void didUpdateWidget(IosStepper old) {
    super.didUpdateWidget(old);
    if (widget.disabled || widget.autorepeat != old.autorepeat || widget.modelValue != old.modelValue) {
      _consumeTap |= _expected != null;
      _expected = null;
      _stop();
    }
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final appearance = skin.liquid ? _ios26(vars, glass: skin.canUseGlass(context)) : _ios18(vars);
    final ink = vars.textColor;
    final source = widget;
    Widget action(int direction) {
      final enabled = _next(direction) != null;
      void step() {
        if (_consumeTap || !mounted || !identical(widget, source) || formBound && !hasCurrentFormValue) return;
        if (_next(direction) case final next?) setValue(next);
      }

      return Expanded(
        child: TouchAction(
          enabled: enabled,
          child: Div(
            disabled: !enabled,
            event: enabled ? Button.wrapEvent(onTap: (_) => step()) : null,
            semantics: .new(
              container: true,
              button: true,
              label: direction < 0 ? widget.decreaseLabel : widget.increaseLabel,
              value: value.toString(),
              enabled: enabled,
              onTap: enabled ? step : null,
            ),
            style: .new(
              height: 40,
              alignment: .center,
              iconSize: 19,
              iconColor: ink,
              borderRadius: .circular(skin.fieldRadius),
              cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
              onDisabled: const .new(opacity: .32),
              onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
              onTap: appearance.pressed,
            ),
            child: direction < 0 ? _minus : _plus,
          ),
        ),
      );
    }

    return SizedBox(
      width: 106,
      height: 44,
      child: TouchActionScope(
        allowMouseDrag: true,
        onPositionChanged: _track,
        child: Div(
          style: appearance.rail,
          child: Row(
            children: [
              action(-1),
              Div(style: .new(width: 1, height: 18, bgColor: ink.withValues(alpha: .2))),
              action(1),
            ],
          ),
        ),
      ),
    );
  }

  static const _minus = Icon.svg(
    '<svg viewBox="0 0 20 20"><path d="M2 10h16" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>',
  );
  static const _plus = Icon.svg(
    '<svg viewBox="0 0 20 20"><path d="M2 10h16M10 2v16" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>',
  );
}
