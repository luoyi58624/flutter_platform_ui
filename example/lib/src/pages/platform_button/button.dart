import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

/// 平台组件入口。默认实现只提供按钮行为，不指定外观。
class PlatformComponents {
  const PlatformComponents();

  static final _current = ValueNotifier<PlatformComponents>(const .new());

  /// 新挂载的按钮从当前实例获取实现。切换实例时通知应用根节点。
  static PlatformComponents get instance => _current.value;
  static set instance(PlatformComponents value) => _current.value = value;

  /// 只在应用根部监听，按钮本身不需要订阅或提供平台 Key。
  static ValueListenable<PlatformComponents> get changes => _current;

  /// 每次挂载都创建独立的状态，不能在多个按钮之间共享。
  ButtonState createButtonState() => .new();
}

/// 各平台共用的按钮声明，实际的 [ButtonState] 由 [PlatformComponents.instance] 创建。
class const Button({
  super.key,

  /// 直接交给 [Div] 的布局、外观和状态样式。
  final Style? style,

  /// 显式设置的键盘激活策略优先于按钮默认行为。
  final Event? event,

  /// [Event.onTap] 的简写。两者同时提供时只调用 [Event.onTap]。
  final EventHandler<TapEventDetails>? onTap,

  /// 禁止交互和读屏激活，保留可读内容。
  final bool disabled = false,

  /// 省略时为普通按钮；传入布尔值时由调用方控制选中状态。
  final bool? selected,

  /// 是否在挂载时申请焦点。
  final bool autofocus = false,

  /// 可选的外部焦点节点，由调用方释放。
  final FocusNode? focusNode,

  /// 按钮内容，其语义合并到按钮节点。
  final Object? child,
}) extends StatefulWidget {
  @override
  // 此处刻意委托给当前平台，每次挂载都返回新的 ButtonState。
  // ignore: no_logic_in_create_state
  ButtonState createState() => PlatformComponents.instance.createButtonState();
}

/// 共用 [Div] 的交互和语义。平台可以提供默认外观，也可以装饰原按钮。
class ButtonState extends State<Button> {
  /// 调用方未声明样式时使用的平台外观。
  @protected
  Style? get defaultStyle => null;

  /// 在已绑定点击、焦点和语义的按钮上附加平台反馈。
  @protected
  Widget decorate(Div button) => button;

  /// 指针、键盘和读屏使用同一个点击回调。
  EventHandler<TapEventDetails>? get _onTap => widget.event?.onTap ?? widget.onTap;

  /// 仅为可点击且未指定策略的按钮启用 Enter 首按、空格松开激活。
  Event? get _event {
    final event = widget.event;
    final tap = _onTap;
    if (tap == null) return event;
    const defaults = EventConfig(keyboardActivation: .button);
    if (event == null) return .new(config: defaults, onTap: tap);
    if (event.config?.keyboardActivation != null) {
      return event.onTap == null ? event.copyWith(onTap: tap) : event;
    }
    return event.copyWith(config: defaults.merge(event.config), onTap: tap);
  }

  /// 读屏激活没有指针坐标。触发时重新读取当前回调和禁用状态。
  void _handleSemanticTap() {
    if (!mounted || widget.disabled) return;
    _onTap?.call(.new(globalPosition: .zero, localPosition: .zero, tapCount: 1));
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final button = Div(
      style: widget.style ?? defaultStyle,
      event: event,
      semantics: .new(
        container: true,
        mergeDescendants: true,
        button: true,
        enabled: !widget.disabled,
        selected: widget.selected,
        onTap: widget.disabled || event?.onTap == null ? null : _handleSemanticTap,
      ),
      disabled: widget.disabled,
      selected: widget.selected ?? false,
      autofocus: widget.autofocus,
      focusNode: widget.focusNode,
      child: widget.child,
    );
    return decorate(button);
  }
}
