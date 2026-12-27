import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PickerFieldState, PickerSession, TimePicker, TimePickerState;
import 'package:flutter/gestures.dart' show computeHitSlop, kTouchSlop;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as flutter show AspectRatio, FocusHighlightMode, InheritedWidget, Semantics;
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import '../../commons/contrast.dart';
import '../../theme.dart';
import '../feedback/dialog_confirm.dart';
import 'input_appearance.dart';
import 'picker_appearance.dart';

/// Material 2 时间字段。输入卡面与日期字段一致，双圈 24 小时表盘只编辑本次草稿。
class M2TimePicker extends TimePicker {
  M2TimePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.hourStep,
    super.minuteStep,
    super.secondStep,
    super.showSeconds,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.focusNode,
    super.placeholder,
    super.semanticLabel,
    super.style,
    this.themeData,
    this.error = false,
  });

  /// 与文本/日期字段共用描边或填充外观。
  final M2InputThemeData? themeData;

  /// 外部错误只改变描边，错误文本仍由 FormItem 展示。
  final bool error;

  @override
  Widget buildTrigger(BuildContext context, PickerFieldState<Duration> state) =>
      PickerAppearance.build(context, state, icon: Icons.access_time, style: style, themeData: themeData, error: error);

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<Duration> session) {
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    final zh = Localizations.maybeLocaleOf(context)?.languageCode == 'zh';
    return M2DialogConfirm.show(
      context,
      style: Style(maxWidth: 328),
      cancelText: labels?.cancelButtonLabel ?? (zh ? '取消' : 'CANCEL'),
      confirmText: labels?.okButtonLabel ?? (zh ? '确定' : 'OK'),
      child: Scroll.single(
        primary: false,
        viewportDecorator: _ClockViewport.wrap,
        child: session.build((context, _) => buildPanel(context, session)),
      ),
    );
  }

  @override
  Widget buildPanel(BuildContext context, PickerSession<Duration> session) => _Clock(picker: this, session: session);

  @override
  TimePickerState createState() => _M2TimePickerState();
}

class _M2TimePickerState extends TimePickerState {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, super.build);
}

/// 滚动内容的纵向约束无界，从视口取得扣除底部操作区和输入法后的真实空间。
class _ClockViewport extends flutter.InheritedWidget {
  const _ClockViewport(this.insets, this.headerHeight, {required super.child});
  final EdgeInsets insets;
  final double headerHeight;
  static const normalHeader = 96.0;

  /// 先收紧上下留白，再缩小盘面；不足以容纳双圈时保留正文滚动，不继续挤压刻度。
  static Widget wrap(BuildContext context, Widget child) => LayoutBuilder(
    builder: (_, box) {
      // 横屏和键盘抬起时优先压缩标题的空白，不能把 6 点刻度藏在固定操作栏下。
      final available = math.max(0.0, box.maxWidth - 32);
      final minDial = math.min(184.0, available);
      final header = (box.maxHeight - minDial - 8).clamp(56.0, normalHeader);
      final room = box.maxHeight - header;
      final diameter = math.min(available, math.max(minDial, room - 8));
      final padding = EdgeInsets.symmetric(
        horizontal: (box.maxWidth - diameter) / 2,
        vertical: ((room - diameter) / 2).clamp(4.0, 16.0),
      );
      return _ClockViewport(padding, header, child: child);
    },
  );

  @override
  bool updateShouldNotify(_ClockViewport oldWidget) =>
      insets != oldWidget.insets || headerHeight != oldWidget.headerHeight;
}

/// 表盘只维护正在编辑的单位，候选与草稿仍来自基础层，不复制步长/边界算法。
class _Clock extends StatefulWidget {
  const _Clock({required this.picker, required this.session});
  final TimePicker picker;
  final PickerSession<Duration> session;
  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  final _dialFocus = FocusNode(debugLabel: 'M2 time dial');
  // 仅键盘打开时直接进入表盘；触摸打开不应抢焦或滚动正文。
  late final _focusOnOpen = FocusManager.instance.highlightMode == flutter.FocusHighlightMode.traditional;
  // 表盘打开期间只通知画布重绘；鼠标移动不重建标题、数字或选项列表。
  final _preview = ValueNotifier<({Offset center, bool pressed})?>(null);
  int _part = 0;
  int? _dragPointer;
  Duration? _dragStart;
  static const _units = ['小时', '分钟', '秒'];
  static String _digits(int value) => value.toString().padLeft(2, '0');

  /// 退场后读屏/键盘旧回调不能再切换单位或重建已释放的表盘。
  void _selectPart(int part) {
    if (!mounted || !widget.session.active) return;
    _preview.value = null;
    _dialFocus.requestFocus();
    setState(() => _part = part);
  }

  /// 取消的是当前这一笔拖动，保留此前已在面板内选好的其他单位。
  void _cancelDrag() {
    final previous = _dragStart;
    _dragStart = null;
    _dragPointer = null;
    if (previous != null && mounted && widget.session.active) widget.session.select(previous);
  }

  @override
  void dispose() {
    _preview.dispose();
    _dialFocus.dispose();
    super.dispose();
  }

  /// 自定义秒步长没有整五刻度时，保留当前值，其他可见数字至少相距 4 分钟/秒。
  static Iterable<int> _minuteTicks(List<int> values, int current) {
    final ticks = [current];
    for (final value in values) {
      if (values.length == 60 && value % 5 != 0) continue;
      if (ticks.every((other) {
        final gap = (value - other).abs();
        return gap >= 4 && gap <= 56;
      })) {
        ticks.add(value);
      }
    }
    return ticks;
  }

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final viewport = context.dependOnInheritedWidgetOfExactType<_ClockViewport>();
    final part = _part;
    final draft = widget.session.value;
    final resolved = widget.picker.resolveParts(draft)!;
    final columns = resolved.columns;
    final selected = resolved.selected;
    final values = columns[part];
    final current = selected[part];
    final hour = _part == 0;
    final index = values.indexOf(current);
    final (:background, :surface, :ink) = PickerAppearance.header(vars);
    final muted = M2Contrast.readableInk(ink.withValues(alpha: .64), surface, contrast: ink);
    // 临界色的标题若直接叠加文字色会冲淡数字，改向另一侧着色。
    final tint =
        M2Contrast.isReadable(
          ink.computeLuminance(),
          Color.alphaBlend(ink.withValues(alpha: .16), surface).computeLuminance(),
        )
        ? ink
        : ink == vars.black
        ? vars.white
        : vars.black;
    final hover = Style(bgColor: tint.withValues(alpha: .08), color: ink);
    final pressed = Style(bgColor: tint.withValues(alpha: .16), color: ink);
    final focused = Style(
      bgColor: tint.withValues(alpha: .12),
      color: ink,
      outline: Outline(outlineWidth: 2, outlineColor: ink),
    );
    // 指针、轴心和选中圆点会重叠。预先合成一次，半透明品牌色才不会在交点重复着色。
    final face = Color.alphaBlend(vars.currentColor.withValues(alpha: .12), vars.currentBgColor);
    final accent = M2Contrast.readableInk(Color.alphaBlend(vars.primary, face), face, minimum: 3);
    final onAccent = PickerAppearance.onColor(vars, accent);

    // 两次按键或读屏调节可能落在同一帧，第二次必须从最新草稿出发，不能复用构建时的索引。
    void choose(int value, {bool advance = false, bool relative = false}) {
      if (!mounted || !widget.session.active || part != _part) return;
      _preview.value = null;
      final latest = draft == widget.session.value ? resolved : widget.picker.resolveParts(widget.session.value)!;
      final next = List<int>.of(latest.selected);
      if (relative) {
        final choices = latest.columns[part];
        final target = choices.indexOf(next[part]) + value;
        if (target < 0 || target >= choices.length) return;
        next[part] = choices[target];
      } else {
        next[part] = value;
      }
      widget.session.select(TimePicker.duration(next));
      if (advance && part + 1 < columns.length) _selectPart(part + 1);
    }

    void adjust(int direction) => choose(direction, relative: true);

    Widget step(int direction) {
      final enabled = direction < 0 ? index > 0 : index + 1 < values.length;
      void action() => adjust(direction);
      return Div(
        key: ValueKey(direction < 0 ? 'time-decrease' : 'time-increase'),
        disabled: !enabled,
        style: Style(
          userSelect: .none,
          width: 48,
          height: 48,
          alignment: .center,
          iconSize: 24,
          iconColor: ink,
          borderRadius: .circular(24),
          cursor: SystemMouseCursors.click,
          onHover: enabled ? hover : null,
          onTap: enabled ? pressed : null,
          onDisabled: Style(opacity: .38, cursor: SystemMouseCursors.forbidden),
          onFocusVisible: focused,
        ),
        event: Button.wrapEvent(onTap: (_) => action()),
        semantics: Semantics(
          container: true,
          button: true,
          mergeDescendants: true,
          enabled: enabled,
          label: '${direction < 0 ? '减少' : '增加'}${_units[_part]}',
          onTap: enabled ? action : null,
        ),
        child: ExcludeSemantics(child: Div(child: direction < 0 ? Icons.remove : Icons.add)),
      );
    }

    return Column(
      mainAxisSize: .min,
      children: [
        Div(
          style: Style(
            minHeight: viewport?.headerHeight ?? _ClockViewport.normalHeader,
            maxHeight: viewport?.headerHeight ?? _ClockViewport.normalHeader,
            alignment: .center,
            bgColor: background,
            color: ink,
            fontSize: 36,
          ),
          child: Row(
            textDirection: .ltr,
            children: [
              step(-1),
              Expanded(
                child: FittedBox(
                  fit: .scaleDown,
                  child: Row(
                    mainAxisSize: .min,
                    textDirection: .ltr,
                    children: [
                      for (final (part, value) in selected.indexed) ...[
                        if (part != 0) Div(child: ':'),
                        Div(
                          key: ValueKey('time-part-$part'),
                          selected: part == _part,
                          event: Button.wrapEvent(onTap: (_) => _selectPart(part)),
                          semantics: Semantics(
                            container: true,
                            button: true,
                            selected: part == _part,
                            enabled: true,
                            label: _units[part],
                            value: _digits(value),
                            onTap: () => _selectPart(part),
                          ),
                          style: Style(
                            userSelect: .none,
                            minWidth: 56,
                            minHeight: 56,
                            alignment: .center,
                            color: part == _part ? ink : muted,
                            fontSize: 36,
                            cursor: SystemMouseCursors.click,
                            // 中间亮度的标题上，各单位可能同色；活动单位仍须清晰可辨。
                            border: part == _part
                                ? Border.only(borderBottom: BorderSide(borderWidth: 2, borderColor: ink))
                                : null,
                            onHover: hover,
                            onTap: pressed,
                            onFocusVisible: focused,
                          ),
                          child: ExcludeSemantics(child: Div(child: _digits(value))),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              step(1),
            ],
          ),
        ),
        Padding(
          padding: viewport?.insets ?? .all(16),
          child: flutter.Semantics(
            container: true,
            slider: true,
            excludeSemantics: true,
            label: '选择${_units[_part]}',
            value: _digits(current),
            increasedValue: index + 1 < values.length ? _digits(values[index + 1]) : null,
            decreasedValue: index > 0 ? _digits(values[index - 1]) : null,
            onIncrease: index + 1 < values.length ? () => adjust(1) : null,
            onDecrease: index > 0 ? () => adjust(-1) : null,
            child: flutter.AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, box) {
                  final radius = box.maxWidth / 2;
                  final center = Offset(radius, radius);
                  Offset point(int value) {
                    final angle = 2 * math.pi * value / (hour ? 12 : 60) - math.pi / 2;
                    final inner = hour && (value == 0 || value > 12);
                    return center + Offset.fromDirection(angle, radius * (inner ? .50 : .82));
                  }

                  // 先按完整表盘判定命中，再校验范围；不能把禁用的 21 点吸附到外圈 9 点。
                  final step = part == 1 ? widget.picker.minuteStep : widget.picker.secondStep;
                  final stops = hour ? [for (var n = 0; n < 24; n++) n] : [for (var n = 0; n < 60; n += step) n];
                  int? nearest(Offset position) {
                    final delta = position - center;
                    final distance = delta.distance;
                    if (distance > radius || distance < radius * .20) return null;
                    final turn = (delta.direction / (2 * math.pi) + .25) % 1;
                    int candidate;
                    if (hour) {
                      // 双圈以两圈半径的中点为分界。12 在外圈顶部，00 在内圈顶部。
                      final outer = ((turn * 12).round() + 11) % 12 + 1;
                      candidate = distance < radius * .66 ? (outer + 12) % 24 : outer;
                    } else {
                      // 非整除步长最后一段长度不足一步，仍按实际角距吸附到 00 或末刻度。
                      final raw = turn * 60;
                      final lower = raw ~/ step * step;
                      final upper = math.min(60, lower + step);
                      candidate = raw - lower <= upper - raw ? lower : upper % 60;
                    }
                    return values.contains(candidate) ? candidate : null;
                  }

                  // 与实际点击共用两圈、步长、边界和中心留空判定。按下只预览，松开才选择。
                  void preview(Offset position, {bool pressed = false}) {
                    if (!mounted || !widget.session.active || part != _part) return;
                    final value = nearest(position);
                    _preview.value = value == null ? null : (center: point(value), pressed: pressed);
                  }

                  void drag(DragEventDetails event) {
                    if (_dragStart == null || _dragPointer != event.pointer) return;
                    final value = nearest(event.localPosition);
                    if (value != null) choose(value);
                  }

                  void key(KeyEventDetails event) {
                    final key = event.logicalKey;
                    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
                      // 与点选刻度一样进入下一单位。最后一项不循环、不提交，也不穿透到父弹窗。
                      if (event.originalEvent is KeyDownEvent && part + 1 < columns.length) _selectPart(part + 1);
                    } else if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.arrowRight) {
                      adjust(1);
                    } else if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowLeft) {
                      adjust(-1);
                    } else if (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end) {
                      choose(key == LogicalKeyboardKey.home ? values.first : values.last);
                    } else {
                      return;
                    }
                    event.preventDefault();
                    event.stopPropagation();
                  }

                  final ticks = hour ? stops : _minuteTicks(stops, current);
                  final settings = MediaQuery.maybeGestureSettingsOf(context);
                  return Div(
                    key: ValueKey('time-dial'),
                    focusNode: _dialFocus,
                    autofocus: _focusOnOpen,
                    style: Style(
                      borderRadius: .circular(radius),
                      onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineColor: accent)),
                    ),
                    event: Event(
                      config: const EventConfig(tapCancelDistance: kTouchSlop),
                      onPointerHover: (e) => preview(e.localPosition),
                      onPointerDown: (e) => preview(e.localPosition, pressed: true),
                      onPointerUp: (_) => _preview.value = null,
                      onPointerCancel: (_) => _preview.value = null,
                      onPointerExit: (_) => _preview.value = null,
                      onKeyDown: key,
                      onKeyRepeat: key,
                      onTap: (event) {
                        if (!mounted || !widget.session.active) return;
                        final value = nearest(event.localPosition);
                        if (value == null) return;
                        _dialFocus.requestFocus();
                        choose(value, advance: true);
                      },
                      onDragDown: (event) {
                        if (event.pointerCount > 1) {
                          _cancelDrag();
                          return;
                        }
                        _dragPointer = nearest(event.localPosition) == null ? null : event.pointer;
                        if (_dragPointer != null) {
                          event.setDragStartDistance(computeHitSlop(event.pointerEvent.kind, settings));
                        }
                      },
                      onDragStart: (event) {
                        // 等到真正起拖才独占；留空中心、禁用刻度和圆外的起点仍能滚动外层。
                        if (!mounted || !widget.session.active || _dragPointer != event.pointer) return;
                        if (!event.eagerGesture(cancelSelfTap: true)) return;
                        _dialFocus.requestFocus();
                        _dragStart = widget.session.value;
                        drag(event);
                      },
                      onDragUpdate: drag,
                      onDragEnd: (event) {
                        if (_dragStart == null || _dragPointer != event.pointer) return;
                        final value = nearest(event.localPosition);
                        if (value == null) return _cancelDrag();
                        _dragPointer = null;
                        _dragStart = null;
                        choose(value, advance: true);
                      },
                      onDragCancel: (event) {
                        if (_dragPointer == event.pointer) _cancelDrag();
                      },
                    ),
                    child: CustomPaint(
                      painter: _Dial(
                        face,
                        accent,
                        point(current),
                        _preview,
                        crossesInnerRing: hour && current >= 1 && current <= 12,
                      ),
                      child: Stack(
                        children: [
                          for (final value in ticks)
                            Positioned(
                              left: point(value).dx - radius * .13,
                              top: point(value).dy - radius * .13,
                              width: radius * .26,
                              height: radius * .26,
                              child: FittedBox(
                                fit: .scaleDown,
                                child: Div(
                                  style: Style(
                                    fontSize: 14,
                                    color: !values.contains(value)
                                        ? vars.currentColor.withValues(alpha: .38)
                                        : (point(value) - point(current)).distance < radius * .16
                                        ? onAccent
                                        : vars.currentColor,
                                  ),
                                  child: _digits(value),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 表盘底色、指针和选择圆点；业务角度由可用刻度映射，不在绘制时改状态。
class _Dial extends CustomPainter {
  _Dial(this.face, this.accent, this.target, this.preview, {required this.crossesInnerRing}) : super(repaint: preview);
  final ValueNotifier<({Offset center, bool pressed})?> preview;
  final bool crossesInnerRing;
  final Color face, accent;
  final Offset target;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()..color = face;
    canvas.drawCircle(center, size.width / 2, paint);
    if (preview.value case final highlight?) {
      paint.color = accent.withValues(alpha: highlight.pressed ? .28 : .16);
      canvas.drawCircle(highlight.center, size.width * (highlight.center == target ? .09 : .065), paint);
    }
    paint
      ..color = accent
      ..strokeWidth = 2;
    canvas.drawCircle(center, 3, paint);
    if (crossesInnerRing) {
      // 外圈选中时指针为内圈的数字留出空隙，不在 00、13…23 上画删除线。
      final hand = target - center;
      canvas.drawLine(center, center + hand * .44, paint);
      canvas.drawLine(center + hand * .78, target, paint);
    } else {
      canvas.drawLine(center, target, paint);
    }
    canvas.drawCircle(target, size.width * .08, paint);
  }

  @override
  bool shouldRepaint(_Dial oldDelegate) =>
      oldDelegate.preview != preview ||
      oldDelegate.face != face ||
      oldDelegate.accent != accent ||
      oldDelegate.target != target ||
      oldDelegate.crossesInnerRing != crossesInnerRing;
}
