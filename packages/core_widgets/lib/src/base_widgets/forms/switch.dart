import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/gestures.dart' show kTouchSlop;

import '../foundation/toggle.dart';
import 'form/index.dart' show FormModelValueMixin;

/// [Tokens.switchControl]：开关各部位可独立配置选中和禁用样式。
@immutable
class const SwitchThemeData({
  /// 交互区。
  final Style? style,

  /// 轨道。
  final Style? trackStyle,

  /// 滑块。
  final Style? thumbStyle,
}) implements ElMergeModel<SwitchThemeData> {
  @override
  SwitchThemeData merge(SwitchThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          trackStyle: trackStyle?.merge(other.trackStyle) ?? other.trackStyle,
          thumbStyle: thumbStyle?.merge(other.thumbStyle) ?? other.thumbStyle,
        );
}

/// 在开关内部绘制外观，选中状态通过 Div.of(context).isSelected 读取。
typedef SwitchBuilder = Widget Function(BuildContext context, bool loading);

/// 带简易轨道和滑块的开关，支持表单绑定和异步确认。
class const Switch({
  super.key,
  super.value,
  super.modelValue,

  /// 禁止交互和聚焦。异步等待不等于禁用，等待时保留焦点。
  final bool disabled = false,

  /// 可选的外部焦点节点。
  final FocusNode? focusNode,

  /// 交互区域的样式，支持 [Style.onSelected] 等状态变体。
  final Style? style,

  /// 替换默认轨道和滑块。只传 [style] 时保留纯样式绘制。
  final SwitchBuilder? builder,

  /// 在指示器外围排版标题、说明等非交互内容，整块共用开关的焦点、点击和读屏动作。
  /// 提供时仅指示器接收水平拖动；不要把第二个按钮或手势放进标签。
  final Widget Function(Widget indicator)? labelBuilder,

  /// 装饰已配置交互和语义的开关，例如让波纹跟随滑块。
  /// 异步等待时语义 enabled 为 false，装饰器应跳过新的按压反馈。
  final Widget Function(Div item)? itemBuilder,

  /// 为有滑块的外观启用水平拖动。extent 由实际拖动区域尺寸求两端的中心间距。
  /// 仅在横向拖动开始时测量一次；返回 0 表示当前宽度没有可拖动空间。
  /// preview 只在水平手势获胜后接收逻辑位置（关为 0、开为 1），结束或取消传 null。
  /// 松手越过中点才走一次正常切换；不提供时不注册拖动事件。
  final ({double Function(Size size) extent, ValueChanged<double?> preview})? drag,

  /// 用户请求切换时接收目标值；返回 Future 时先加载，成功后才提交值。
  ///
  /// 同步返回时立即提交；抛出异常或 Future 失败时保留原值并报告错误。
  /// 外部模型改值仍会触发此回调，但不会延迟或回滚外部写入。
  final FutureOr<void> Function(bool)? _onChanged,
}) extends ModelValue<bool> {
  @override
  FutureOr<void> Function(bool)? get onChanged => _onChanged;

  @override
  State<Switch> createState() => _SwitchState();
}

class _SwitchState extends ToggleState<Switch> with FormModelValueMixin<Switch, bool> {
  Object? _boundSource;
  String? _boundProp;
  int _bindingRevision = 0;
  int _valueRevision = 0;
  int _pendingChanges = 0;

  /// 异步回调尚未完成时保留焦点，暂不接受新的切换。
  bool get loading => _pendingChanges != 0;

  Object? get _source => widget.modelValue ?? formState?.resetIdentity;
  bool get _stillBound => identical(_source, _boundSource) && _boundProp == formProp;

  /// 重置可能原地恢复同一个 Map 且字段值不变。即使没有值变更，也要丢弃旧手势和旧确认。
  void _checkBinding() {
    if (_stillBound) return;
    _boundSource = _source;
    _boundProp = formProp;
    _bindingRevision++;
    _pendingChanges = 0;
    _resetDrag();
  }

  int? _pointer;
  double _downX = 0, _extent = 0;
  double? _preview;

  @override
  Event get toggleEvent {
    if (widget.labelBuilder != null) return _labelEvent;
    return widget.drag == null || loading ? super.toggleEvent : _slideEvent;
  }

  // 大范围滑动后指针仍可能留在行内，不能把翻页或未被消费的横滑当作点击。
  late final _labelEvent = super.toggleEvent.copyWith(
    config: const EventConfig(keyboardActivation: .space, tapCancelDistance: kTouchSlop),
  );

  // 独立开关仍在原节点同时处理点击和拖动，不添加额外的命中层。
  late final _slideEvent = _withDrag(super.toggleEvent, context);

  Event _withDrag(Event event, BuildContext handle) => event.copyWith(
    onDragDown: (DragEventDetails event) {
      // 引擎允许拖动换指且不会重发 Start。开关没有接力语义，必须主动结束第一指预览。
      if (event.pointerCount > 1 || _preview != null) {
        _resetDrag();
        return;
      }
      _pointer = event.pointer;
      _downX = event.localX;
      // 触摸默认的 18 像素可能超过整个滑块行程，导致拖到一半仍被当成点击。
      // 只给短距离的横向手势留出轻微抖动，鼠标仍沿用设备自身的精准容差。
      if (event.pointerEvent.kind == .touch) event.setDragStartDistance(4);
    },
    onHorizontalDragStart: (DragEventDetails event) {
      // 回拖到点击热区再抬起也只算拖动；按下时不能提前抢走父级的纵向滚动。
      if (event.pointer != _pointer) return;
      _extent = widget.drag?.extent(handle.size ?? Size.zero) ?? 0;
      if (!_extent.isFinite || _extent <= 0 || !event.eagerGesture(cancelSelfTap: true)) {
        _resetDrag();
        return;
      }
      _move(event);
    },
    onHorizontalDragUpdate: _move,
    onHorizontalDragEnd: (event) => _move(event, end: true),
    onHorizontalDragCancel: (event) {
      if (event.pointer == _pointer) _resetDrag();
    },
  );

  /// 以按下点为基准，避免点击滑块边缘或超过起拖阈值时突然跳位。
  /// 只给外观预览，不写模型、不校验表单，也不接管父级纵向滚动。
  void _move(DragEventDetails event, {bool end = false}) {
    final drag = widget.drag;
    if (event.pointer != _pointer || widget.disabled || loading || drag == null) return;
    final delta = (event.localX - _downX) / _extent;
    final offset = Directionality.of(context) == .rtl ? -delta : delta;
    final position = ((value ? 1.0 : 0.0) + offset).clamp(0.0, 1.0);
    if (end) {
      _resetDrag();
      if (value ? position < .5 : position > .5) toggle();
    } else if (_preview != position) {
      _preview = position;
      drag.preview(position);
    }
  }

  void _resetDrag([Switch? previous]) {
    _pointer = null;
    if (_preview == null) return;
    _preview = null;
    (previous ?? widget).drag?.preview(null);
  }

  @override
  void toggle() {
    if (widget.disabled || loading || _preview != null || !_stillBound) return;
    final next = !value;
    final revision = _valueRevision;
    final result = widget.onChanged?.call(next);
    if (result is Future<void>) {
      _trackChange(result, next: next, revision: revision);
    } else if (mounted && revision == _valueRevision && _stillBound) {
      commitValue(next);
    }
  }

  @override
  void notifyChanged(bool next) {
    final result = widget.onChanged?.call(next);
    if (result is Future<void>) _trackChange(result);
  }

  void _trackChange(Future<void> result, {bool? next, int? revision}) {
    if (_pendingChanges++ == 0 && mounted) setState(() {});
    unawaited(_waitForChange(_bindingRevision, result, next, revision));
  }

  Future<void> _waitForChange(int binding, Future<void> result, bool? next, int? revision) async {
    try {
      await result;
      if (mounted &&
          next != null &&
          binding == _bindingRevision &&
          revision == _valueRevision &&
          !widget.disabled &&
          _stillBound) {
        commitValue(next);
      }
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'core_widgets',
          context: ErrorDescription('while handling Switch.onChanged'),
        ),
      );
    } finally {
      // 同一模型的多个外部通知共享忙碌状态；旧绑定的完成不能扣减新计数。
      if (binding == _bindingRevision && --_pendingChanges == 0 && mounted) setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkBinding();
  }

  @override
  void didChangeValue(bool previous) {
    _resetDrag();
    _valueRevision++;
    super.didChangeValue(previous);
  }

  @override
  void didUpdateWidget(covariant Switch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkBinding();
    if (oldWidget.drag != null &&
        (widget.drag == null || (widget.labelBuilder == null) != (oldWidget.labelBuilder == null))) {
      _resetDrag(oldWidget);
    }
    if (widget.value != oldWidget.value || widget.disabled != oldWidget.disabled) {
      _resetDrag();
      _valueRevision++;
    }
  }

  /// 点击留在整行。指示器单独参加横拖，文字上的横滑仍可交给外层分页。
  /// 异步等待只暂停内部事件，不卸载滑块的动画和波纹锚点。
  Widget _buildIndicator(BuildContext context) {
    final indicator =
        widget.builder?.call(context, loading) ??
        Div(
          style: .new(
            width: 40,
            height: 22,
            padding: const .all(3),
            borderRadius: const .all(.circular(11)),
            direction: Directionality.maybeOf(context),
            alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            bgColor: .new(value ? 0xff2861dd : 0xff78869b),
            opacity: loading ? .6 : 1,
          ),
          child: const Div(
            style: .new(width: 16, height: 16, borderRadius: .all(.circular(8)), bgColor: .new(0xffffffff)),
          ),
        );
    final label = widget.labelBuilder;
    if (label == null) return indicator;
    if (widget.drag == null) return label(indicator);
    return label(
      Builder(
        builder: (handle) =>
            Div(event: widget.disabled || loading ? null : _withDrag(const Event(), handle), child: indicator),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = !widget.disabled && !loading;
    final style = StyleContext(context).getVar<SwitchThemeData>(Tokens.switchControl)?.style;
    final styleOnly = widget.builder == null && widget.style != null && widget.labelBuilder == null;
    final item = buildToggle(
      focusNode: widget.focusNode,
      style: style?.merge(widget.style) ?? widget.style ?? (widget.builder == null ? ToggleState.defaultStyle : null),
      disabled: widget.disabled,
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        toggled: value,
        enabled: active,
        onTap: active ? toggle : null,
      ),
      builder: styleOnly ? null : _buildIndicator,
    );
    return widget.itemBuilder?.call(item) ?? item;
  }
}
