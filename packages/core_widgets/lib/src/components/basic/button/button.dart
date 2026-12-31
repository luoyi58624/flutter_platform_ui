import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElMergeModel, ElModelGenerator;

import '../../app/index.dart' show ComponentVariant, Components, ThemeType, Tokens;

part 'button.g.dart';
part 'theme.dart';

/// 普通按钮的声明。应用选择实现，每个挂载位置有独立的 [ButtonState]。
class Button extends StatefulWidget {
  const Button({
    super.key,
    this.type,
    this.variant = .base,
    this.style,
    this.event,
    this.onTap,
    this.disabled = false,
    this.loading = false,
    this.selected,
    this.block = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.child,
  });

  /// 按字段覆盖按钮默认样式。指定宽度或高度时不再受主题中同方向的最小尺寸限制。
  final Style? style;

  /// 可覆盖键盘激活策略。显式的 [Event.onTap] 优先于 [onTap]。
  final Event? event;

  /// 指针、键盘和读屏共用的激活回调。
  final EventHandler<TapEventDetails>? onTap;

  /// 禁止交互和读屏激活，仍保留内容和名称。
  final bool disabled;

  /// 由调用方控制。null 是普通按钮，false 是可选但未选中。
  final bool? selected;

  /// 占满可用宽度，显式宽度优先。
  final bool block;

  /// 语义色，未指定时使用平台默认配色。
  final ThemeType? type;

  /// 按钮的表现形式，由当前平台实现绘制。
  final ComponentVariant variant;

  /// 显示进度时保留内容测量和读屏名称，拒绝重复提交。
  final bool loading;

  /// 挂载时自动申请焦点。
  final bool autofocus;

  /// 外部焦点节点，由调用方释放。
  final FocusNode? focusNode;

  /// 没有可读文字时提供按钮的名称。
  final String? semanticLabel;

  /// 文字、图标或自定义内容。
  final Object? child;

  /// 由应用指定具体的 State，工厂每次均创建新实例。
  @override
  // ignore: no_logic_in_create_state
  ButtonState createState() => Components.instance.createButtonState();

  static const _buttonConfig = EventConfig(keyboardActivation: .button);

  /// 优先使用 [event] 中的点击回调。默认 Enter 首按、空格松开时激活，
  /// 可通过 [EventConfig.keyboardActivation] 覆盖，不影响自定义按键回调。
  static Event? wrapEvent({Event? event, EventHandler<TapEventDetails>? onTap}) {
    final tap = event?.onTap ?? onTap;
    if (tap == null) return event;
    if (event == null) return .new(config: _buttonConfig, onTap: tap);
    if (event.onTap != null && event.config?.keyboardActivation != null) return event;
    return event.copyWith(config: _buttonConfig.merge(event.config), onTap: tap);
  }

  /// 将同一个点击回调提供给读屏操作；禁用或未声明点击时不提供语义点击。
  static Semantics wrapSemantics({
    bool disabled = false,
    bool? selected,
    String? label,
    EventHandler<TapEventDetails>? onTap,
  }) => .new(
    container: true,
    mergeDescendants: true,
    button: true,
    selected: selected,
    label: label,
    enabled: !disabled,
    onTap: disabled || onTap == null
        ? null
        : () => onTap(.new(globalPosition: .zero, localPosition: .zero, tapCount: 1)),
  );
}

/// 负责绑定一次交互和语义。平台实现只需计算自己的外观与内容。
class ButtonState extends State<Button> {
  /// 本次构建合并实例样式后的结果，供 [buildButton] 和 [buildChild] 使用。
  Style get style => _style;
  late Style _style;

  /// 交互节点和读屏操作使用相同的禁用条件。
  bool get disabled => widget.disabled || widget.loading;

  /// 语义系统可能保留旧闭包。实际激活时只读取当前声明。
  void _activate(TapEventDetails details) {
    if (!mounted || disabled) return;
    (widget.event?.onTap ?? widget.onTap)?.call(details);
  }

  /// 平台在 `super.buildDefaultStyle()` 上补充自己的外观，实例样式由 [build] 最后合并。
  @protected
  @mustCallSuper
  Style buildDefaultStyle() {
    final theme = StyleContext(context).getVar<ButtonThemeData>(Tokens.button);
    return .new(
      alignment: .center,
      width: widget.block ? '100%' : null,
      widthFactor: widget.block ? null : 1,
      heightFactor: 1,
      userSelect: .none,
      minWidth: theme?.minWidth,
      minHeight: theme?.minHeightFor(block: widget.block),
      borderRadius: theme?.rounded == null ? null : .circular(theme!.rounded!),
      fontSize: theme?.fontSize,
      fontWeight: theme?.fontWeight,
      iconSize: theme?.iconSize,
      bgColor: theme?.bgColor,
      padding: theme?.padding,
    );
  }

  /// 平台跟踪指针时，保留声明中的点击、键盘和自定义事件。
  @protected
  Event? buildEvent() => Button.wrapEvent(event: widget.event, onTap: widget.onTap);

  /// 根据 [buildEvent] 返回的事件构建按钮语义，只有绑定了点击事件才提供读屏激活。
  @protected
  Semantics buildSemantics(Event? event) => Button.wrapSemantics(
    disabled: disabled,
    selected: widget.selected,
    label: widget.semanticLabel,
    onTap: event?.onTap == null ? null : _activate,
  );

  /// 加载期间仍用原内容测量，避免按钮跳宽。
  @protected
  Object? buildChild() {
    if (!widget.loading) return widget.child;
    return Stack(
      children: [
        Div(style: const .new(opacity: 0), child: widget.child),
        Positioned.fill(
          child: Center(
            child: Progress.circle(
              color: style.color ?? StyleContext(context).textStyle.color ?? const .new(0xff808080),
              style: const .new(width: 18, height: 18),
            ),
          ),
        ),
      ],
    );
  }

  /// 构造最终交互节点；品牌可在返回的 Div 上挂载反馈，不再构造第二颗按钮。
  @protected
  Widget buildButton() {
    final event = buildEvent();
    return Div(
      style: style,
      event: event,
      semantics: buildSemantics(event),
      disabled: disabled,
      selected: widget.selected ?? false,
      autofocus: widget.autofocus,
      focusNode: widget.focusNode,
      child: buildChild(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final local = widget.style;
    var defaults = buildDefaultStyle();
    // 只解除显式尺寸所在方向的默认下限，实例指定的最小尺寸仍然有效。
    if (local?.width != null) defaults = defaults.copyWith(minWidth: null);
    if (local?.height != null) defaults = defaults.copyWith(minHeight: null);
    _style = defaults.merge(local);
    final button = buildButton();
    return widget.block ? button : Center(widthFactor: 1, heightFactor: 1, child: button);
  }
}
