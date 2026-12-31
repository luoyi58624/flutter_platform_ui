import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show Components, ThemeType, TokenExt, Tokens;
import '../../overlays/tooltip/tooltip.dart' show Tooltip;
import '../button/button.dart' show Button;

/// 只显示图标的按钮。用 [tooltip] 提示操作，或通过 [semanticLabel] 单独指定读屏名称。
/// 热区和图标样式由 [Tokens.iconButton] 提供，不继承普通按钮的最小宽度和内边距。
class const IconButton({
  super.key,

  /// 字体图标、矢量图标或自定义组件。
  required final Object icon,

  /// 指针、键盘和读屏共用的激活动作。
  final EventHandler<TapEventDetails>? onTap,

  /// 完整交互配置，显式的 [Event.onTap] 优先于 [onTap]。
  final Event? event,

  /// 悬停或长按时的提示。未指定或为空时不创建提示组件。
  final String? tooltip,

  /// 只向读屏提供的操作名称。
  final String? semanticLabel,

  /// 禁止激活，保留图标和操作名称。
  final bool disabled = false,

  /// 保留原图标的位置，显示进度环并禁止重复激活。
  final bool loading = false,

  /// 平台用于绘制图标的语义色。
  final ThemeType? type,

  /// 按字段覆盖 [Tokens.iconButton] 提供的热区和图标样式。
  final Style? style,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  IconButtonState createState() => Components.instance.createIconButtonState();
}

/// 图标按钮的热区、图标与提示由当前平台独立构建。
class IconButtonState extends State<IconButton> {
  /// 本次构建合并实例样式后的结果，供 [buildButton] 和 [buildIcon] 使用。
  Style get style => _style;
  late Style _style;

  /// 禁用和加载时都不接受激活。
  bool get disabled => widget.disabled || widget.loading;

  /// 图标居中，默认按内容收缩。平台可以指定自己的热区和反馈样式。
  @protected
  @mustCallSuper
  Style buildDefaultStyle() => const Style(
    alignment: .center,
    widthFactor: 1,
    heightFactor: 1,
    userSelect: .none,
  ).merge(StyleContext(context).getStyle(Tokens.iconButton));

  /// 即使读屏保留了旧操作，也只激活当前仍可用的图标。
  void _activate(TapEventDetails details) {
    if (!mounted || disabled) return;
    (widget.event?.onTap ?? widget.onTap)?.call(details);
  }

  /// 只有实际绑定了点击事件，才向读屏提供激活动作。
  @protected
  Semantics buildSemantics(Event? event) => Button.wrapSemantics(
    disabled: disabled,
    label: widget.semanticLabel,
    onTap: event?.onTap == null ? null : _activate,
  );

  /// 加载时隐藏而不替换图标，保留自定义图标的状态和尺寸。
  @protected
  Widget buildIcon() {
    final icon = widget.icon;
    return Div(style: widget.loading ? const .new(opacity: 0) : null, child: icon is IconData ? Icon(icon) : icon);
  }

  /// 默认进度环占用图标的位置，不参与热区测量。
  @protected
  Widget buildButton() {
    final event = Button.wrapEvent(event: widget.event, onTap: widget.onTap);
    final size = style.iconSize ?? 24;
    return Div(
      style: style,
      event: event,
      semantics: buildSemantics(event),
      disabled: disabled,
      child: Stack(
        alignment: .center,
        children: [
          buildIcon(),
          if (widget.loading)
            Positioned.fill(
              child: Center(
                child: Progress.circle(
                  strokeWidth: 2,
                  color: style.iconColor ?? style.color ?? StyleContext(context).iconColor,
                  style: .new(width: size, height: size),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 包装平台提示，提示和按钮的点击动作由同一个语义节点提供。
  @protected
  Widget buildTooltip(String message, Widget child) => Tooltip(message: message, child: child);

  @override
  Widget build(BuildContext context) {
    _style = buildDefaultStyle().merge(widget.style);
    final button = buildButton();
    final message = widget.tooltip;
    if (message == null || message.isEmpty) return button;
    return MergeSemantics(child: buildTooltip(message, button));
  }
}
