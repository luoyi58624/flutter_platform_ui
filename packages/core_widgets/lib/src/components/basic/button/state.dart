part of 'button.dart';

/// 负责绑定一次交互和语义。平台实现只需计算自己的外观与内容。
class ButtonState extends State<Button> {
  /// 当前声明是否为 [Button.raw]。平台在构建前准备视觉资源时也应跳过它。
  @protected
  bool get isRaw => widget._raw;

  /// 合并实例样式后的最终按钮样式。
  Style get style => _style;
  late Style _style;

  /// 本次构建从祖先读取的 [Tokens.button]。[Button.raw] 始终返回空预设。
  ButtonThemeData get themeData => _themeData;
  late ButtonThemeData _themeData;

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
    return .new(
      alignment: .center,
      width: widget.block ? '100%' : null,
      widthFactor: widget.block ? null : 1,
      heightFactor: 1,
      userSelect: .none,
      minWidth: themeData.minWidth,
      minHeight: themeData.minHeightFor(block: widget.block),
      borderRadius: themeData.rounded == null ? null : .circular(themeData.rounded!),
      fontSize: themeData.fontSize,
      fontWeight: themeData.fontWeight,
      iconSize: themeData.iconSize,
      bgColor: themeData.bgColor,
      padding: themeData.padding,
    );
  }

  /// 仅合并调用方事件和按钮键盘策略，不安装平台视觉反馈。
  Event? get _declaredEvent => Button.wrapEvent(event: widget.event, onTap: widget.onTap);

  /// 平台跟踪指针时，保留声明中的点击、键盘和自定义事件。
  @protected
  Event? buildEvent() => _declaredEvent;

  /// 只有实际绑定了点击事件才提供读屏激活。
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
              trackColor: const .new(0),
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
  Widget buildButton() => _surface(style, buildEvent(), buildChild());

  /// 两种构造共用唯一的交互节点，避免自绘按钮另行实现焦点和读屏激活。
  Div _surface(Style? style, Event? event, Object? child) => .new(
    style: style,
    event: event,
    semantics: buildSemantics(event),
    disabled: disabled,
    selected: widget.selected ?? false,
    autofocus: widget.autofocus,
    focusNode: widget.focusNode,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final local = widget.style;
    // 同一挂载位置可以切换构造。先清除上次预设，再绕过平台样式、内容包装和按压反馈。
    if (isRaw) {
      _themeData = const .new();
      _style = local ?? const .new();
      return _surface(local, _declaredEvent, widget.child);
    }
    _themeData = StyleContext(context).getVar<ButtonThemeData>(Tokens.button)!;
    var defaults = buildDefaultStyle();
    // 只解除显式尺寸所在方向的默认下限，实例指定的最小尺寸仍然有效。
    if (local?.width != null) defaults = defaults.copyWith(minWidth: null);
    if (local?.height != null) defaults = defaults.copyWith(minHeight: null);
    _style = defaults.merge(local);
    final button = buildButton();
    return widget.block ? button : Center(widthFactor: 1, heightFactor: 1, child: button);
  }
}
