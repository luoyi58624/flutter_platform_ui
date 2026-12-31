import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElMergeModel, ElModelGenerator;

import '../../app/index.dart' show ComponentVariant, Components, ThemeType, Tokens;

part 'button.g.dart';

/// [Button] 和按钮组可通过上层的 [Tokens.button] 指定预设。
@ElModelGenerator.copy()
@immutable
class ButtonThemeData with _$ButtonThemeData {
  const ButtonThemeData({
    this.height,
    this.blockHeight,
    this.rounded,
    this.fontSize,
    this.iconSize,
    this.bgColor,
    this.borderWidth,
    this.borderColor,
  });

  /// 块级按钮和铺满的按钮组优先使用 [blockHeight]。
  double? heightFor({required bool block}) => block ? blockHeight ?? height : height;

  /// 普通按钮的最小高度。基础按钮显式指定实例样式时不读取此预设。
  final double? height;

  /// 块级按钮的最小高度，省略时使用 [height]。
  final double? blockHeight;

  /// 按钮圆角半径，0 表示直角。
  final double? rounded;

  /// 按钮文字大小。
  final double? fontSize;

  /// 按钮内容继承的图标尺寸。
  final double? iconSize;

  /// 预设背景色。预设中未指定时不填充背景。
  final Color? bgColor;

  /// 描边宽度。只指定颜色时默认为 1，设为 0 关闭描边。
  final double? borderWidth;

  /// 描边颜色。品牌的描边按钮可在未指定时跟随前景色。
  final Color? borderColor;

  /// 基础按钮的统一描边。没有配置边框时不创建装饰。
  Border? get border {
    final width = borderWidth ?? (borderColor == null ? 0.0 : 1.0);
    return width > 0 ? .all(borderWidth: width, borderColor: borderColor) : null;
  }
}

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

  /// 基础按钮传入样式时整份替代预设；平台按钮将其合并到平台外观之上。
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
  /// 语义系统可能保留旧闭包。实际激活时只读取当前声明。
  void _activate(TapEventDetails details) {
    if (!mounted || widget.disabled || widget.loading) return;
    (widget.event?.onTap ?? widget.onTap)?.call(details);
  }

  /// 只在没有实例样式时订阅上层主题；按钮自身的变量仍留给后代。
  @protected
  Style buildStyle() {
    final style = widget.style;
    if (style != null) return style;
    final theme = StyleContext(context).getVar<ButtonThemeData>(Tokens.button);
    if (theme == null) return const .new();
    return .new(
      minHeight: theme.heightFor(block: widget.block),
      borderRadius: theme.rounded == null ? null : .circular(theme.rounded!),
      fontSize: theme.fontSize,
      iconSize: theme.iconSize,
      bgColor: theme.bgColor,
      border: theme.border,
    );
  }

  /// 平台跟踪指针时，保留声明中的点击、键盘和自定义事件。
  @protected
  Event? buildEvent() => Button.wrapEvent(event: widget.event, onTap: widget.onTap);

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
              color: widget.style?.color ?? StyleContext(context).textStyle.color ?? const .new(0xff808080),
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
    final binding = buildEvent();
    final disabled = widget.disabled || widget.loading;
    final selected = widget.selected;
    final semantics = Button.wrapSemantics(
      disabled: disabled,
      selected: selected,
      label: widget.semanticLabel,
      onTap: binding?.onTap == null ? null : _activate,
    );
    return Div(
      style: buildStyle(),
      event: binding,
      semantics: semantics,
      disabled: disabled,
      selected: selected ?? false,
      autofocus: widget.autofocus,
      focusNode: widget.focusNode,
      child: buildChild(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = buildButton();
    return widget.block ? button : Center(widthFactor: 1, heightFactor: 1, child: button);
  }
}
