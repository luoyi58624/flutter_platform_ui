import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show FormModelValueMixin;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin;

import '../../../app/index.dart';
import '../../skin/glass.dart';

/// 成对的减、加按钮。轻点或用键盘单步调整，长按连发，可在两侧之间滑动。
class CupertinoStepper extends ModelValue<double> {
  /// value 或 modelValue 为空时读取所在表单，否则从 min 起步。
  const CupertinoStepper({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.wraps = false,
    this.autorepeat = true,
    this.disabled = false,
    this.decreaseLabel = '减少',
    this.increaseLabel = '增加',
  }) : assert(min > double.negativeInfinity && max < double.infinity && min <= max),
       assert(step > 0 && step < double.infinity);

  /// 闭区间端点和每步增量。
  final double min, max, step;

  /// 到达端点时是否回到另一端，以及是否允许长按连发。
  final bool wraps, autorepeat;

  /// 禁用两侧操作。
  final bool disabled;

  /// 减少和增加的读屏文案。
  final String decreaseLabel, increaseLabel;

  @override
  State<CupertinoStepper> createState() => _StepperState();
}

class _StepperState extends State<CupertinoStepper>
    with ModelValueMixin<CupertinoStepper, double>, FormModelValueMixin<CupertinoStepper, double>, GlassSurface {
  Timer? _repeat;
  int _side = 0;
  bool _repeated = false;

  @override
  double get defaultValue => widget.min;

  @override
  double? coerceFormValue(Object? raw) => raw is num ? raw.toDouble() : null;

  @override
  bool get needsLens => !widget.disabled;

  double _next(int direction) {
    final current = value.clamp(widget.min, widget.max);
    if (widget.wraps && direction < 0 && current <= widget.min) return widget.max;
    if (widget.wraps && direction > 0 && current >= widget.max) return widget.min;
    // 连续十进制小步长不应在上限前额外出现一次 0.9999999999999999。
    final raw = current + direction * widget.step;
    return double.parse(raw.toStringAsPrecision(14)).clamp(widget.min, widget.max);
  }

  bool _can(int direction) => !widget.disabled && widget.max > widget.min && _next(direction) != value;

  void _advance(int direction) {
    if (_can(direction)) setValue(_next(direction));
  }

  /// TouchAction 负责命中、取消和松手激活；这里只在保持按住同一半边时安排连发。
  /// 跨侧重新计时，移出控件即停。松手后不额外多走一步。
  void _track(Offset? position) {
    if (position == null) {
      _stop();
      scheduleMicrotask(() => _repeated = false);
      return;
    }
    if (!widget.autorepeat || widget.disabled) return;
    final box = context.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(position);
    final rtl = Directionality.of(context) == .rtl;
    final side = !box.size.contains(local) ? 0 : ((local.dx < box.size.width / 2) != rtl ? -1 : 1);
    if (side == _side) return;
    _stop();
    if (side == 0 || !_can(side)) return;
    _side = side;
    _repeat = Timer(const .new(milliseconds: 450), _tick);
  }

  void _tick() {
    if (_side == 0 || !mounted || !_can(_side)) {
      _stop();
      return;
    }
    _repeated = true;
    _advance(_side);
    _repeat = Timer(const .new(milliseconds: 110), _tick);
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
    _side = 0;
  }

  @override
  void didUpdateWidget(CupertinoStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.disabled || !widget.autorepeat || widget.modelValue != oldWidget.modelValue) _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final glass = modern && !MediaQuery.highContrastOf(context);
    final ink = vars.textColor;
    Widget action(int direction) {
      final enabled = _can(direction);
      void step() => _advance(direction);
      return Expanded(
        child: TouchAction(
          enabled: enabled,
          child: Div(
            disabled: !enabled,
            event: enabled
                ? .new(
                    config: const .new(keyboardActivation: .button),
                    behavior: .opaque,
                    onTap: (_) {
                      if (!_repeated) step();
                    },
                  )
                : null,
            semantics: .new(
              container: true,
              properties: .new(
                button: true,
                label: direction < 0 ? widget.decreaseLabel : widget.increaseLabel,
                value: value.toString(),
                enabled: enabled,
                onTap: enabled ? step : null,
              ),
            ),
            style: .new(
              height: 40,
              alignment: .center,
              iconSize: 19,
              iconColor: ink,
              borderRadius: .circular(modern ? 22 : 9),
              cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
              onDisabled: const .new(opacity: .32),
              onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
              onTap: .new(
                bgColor: ink.withValues(alpha: .1),
                gradient: glass ? GlassSurface.glow(.topCenter, dark: vars.isDark) : null,
              ),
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
          style: .new(
            padding: const .all(2),
            borderRadius: .circular(modern ? 22 : 11),
            bgColor: glass ? vars.cardColor.withValues(alpha: .72) : ink.withValues(alpha: .085),
            backdropFilter: glass ? glassFilter : null,
            boxShadow: glass ? GlassSurface.reflections : null,
          ),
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
