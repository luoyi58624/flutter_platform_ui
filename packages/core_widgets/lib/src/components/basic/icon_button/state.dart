part of 'icon_button.dart';

/// 图标按钮的热区、图标与提示由当前平台独立构建。
class IconButtonState extends State<IconButton> {
  /// 本次构建合并实例样式后的结果，供 [buildButton] 和 [buildIcon] 使用。
  Style get style => _style;
  late Style _style;

  /// 本次构建从祖先读取的 [Tokens.iconButton]。
  IconButtonThemeData get themeData => _themeData;
  late IconButtonThemeData _themeData;

  /// 禁用和加载时都不接受激活。
  bool get disabled => widget.disabled || widget.loading;

  /// 图标居中，移除热区留白时按内容收缩。局部样式可单独覆盖宽高。
  @protected
  @mustCallSuper
  Style buildDefaultStyle() {
    final theme = themeData;
    final size = StyleContext(context).removeHitPadding ? null : theme.size;
    return .new(
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      width: size,
      height: size,
      iconSize: theme.iconSize,
      borderRadius: theme.rounded == null ? null : .circular(theme.rounded!),
    );
  }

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
                  style: .new(width: style.iconSize, height: style.iconSize),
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
    final theme = StyleContext(context).getVar<IconButtonThemeData>(Tokens.iconButton);
    assert(theme != null, '请在 App 或祖先 Div 的 style.vars 中配置 Tokens.iconButton。');
    _themeData = theme!;
    _style = buildDefaultStyle().merge(widget.style);
    final button = buildButton();
    final message = widget.tooltip;
    if (message == null || message.isEmpty) return button;
    return MergeSemantics(child: buildTooltip(message, button));
  }
}
