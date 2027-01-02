part of 'tag.dart';

/// 通过 GlobalKey 读取选中状态、切换或关闭标签。
class TagState extends State<Tag> with ModelValueMixin<Tag, Object>, FormModelValueMixin<Tag, Object> {
  @override
  bool get defaultValue => false;

  // 组内的表单字段属于列表，独立 toggle 不能向同一个字段写入布尔值。
  @override
  bool get formBound => super.formBound && CheckboxGroup.maybeOf(context, listen: false)?.widget is! TagGroup;

  @override
  void didUpdateWidget(Tag oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 同一个 key 在两种构造间切换时，即使业务值也是 bool，也要重新读取当前模式的值。
    if (widget.isToggle != oldWidget.isToggle) receiveValue(initialValue);
  }

  CheckboxGroupState? _group;

  /// 关闭模式由标签组统一决定，组外使用实例设置。
  bool get closable => (_group?.widget as TagGroup?)?.closable ?? (widget.onClose != null);

  /// 是否可切换选中状态。
  bool get selectable => widget.isToggle || (_group != null && !closable);

  /// 主体是否响应点击或键盘激活。
  bool get interactive => selectable || widget.onPressed != null;

  /// 独立布尔值或在分组中的选择状态。
  bool get selected => widget.isToggle ? value == true : !closable && (_group?.hasElement(value) ?? false);

  /// 包含分组数量限制的有效禁用态。
  bool get disabled {
    final scope = _group;
    if (widget.disabled || scope == null) return widget.disabled;
    if (closable) return !interactive && scope.disabledRemove;
    return scope.isLimited(value);
  }

  /// 可关闭组的数量下限只限制删除，主体仍可执行独立操作。
  bool get closeDisabled => widget.disabled || (_group?.disabledRemove ?? false);

  // 组模型同步更新，Wrap 下一帧才卸载旧节点。这段间隔内不能重复通知或激活已移除项。
  bool get _removed => closable && _group?.hasElement(value) == false;

  bool get _canPress => mounted && interactive && !disabled && !_removed;

  /// 指针、键盘和辅助技术共用同一激活入口。
  void press() {
    if (!_canPress) return;
    if (selectable) selected = !selected;
    widget.onPressed?.call();
  }

  /// 只更新选择，不执行主体的按下回调。
  set selected(bool next) {
    if (!mounted || !selectable || disabled || next == selected) return;
    if (widget.isToggle) {
      setValue(next);
    } else if (next) {
      _group!.addElement(value);
    } else {
      _group!.removeElement(value);
    }
  }

  /// 关闭组内标签会更新列表。独立标签仅发出关闭通知。
  void close() {
    if (!mounted || !closable || closeDisabled || _removed) return;
    _group?.removeElement(value);
    widget.onClose?.call();
  }

  void _press(TapEventDetails event) {
    if (!_canPress) return;
    widget.event?.onTap?.call(event);
    if (!event.defaultPrevented) press();
  }

  static const _closeKey = ValueKey(#tagClose);

  /// 只在键盘实际移除标签后接力。按声明顺序优先下一枚，末项退回上一枚；
  /// 用户在回调里指定的焦点、数量下限和禁用项优先于自动移焦。
  void _activateClose(TapEventDetails event) {
    event.stopPropagation();
    if (!mounted || event.defaultPrevented || _removed) return;
    final source = event.keyEvent == null ? null : FocusManager.instance.primaryFocus;
    close();
    final scope = _group;
    if (source == null || scope == null || !mounted || !_removed || scope.disabledRemove) return;
    FocusManager.instance.applyFocusChangesIfNeeded();
    if (!source.hasPrimaryFocus) return;
    final buttons = <Object, FocusNode>{};
    for (final node in Focus.of(context, createDependency: false).traversalDescendants) {
      final owner = node.context;
      if (owner == null || owner.widget.key != _closeKey || node == source) continue;
      final tag = owner.findAncestorStateOfType<TagState>();
      if (tag != null && tag._group == scope && !tag.closeDisabled && !tag._removed) buttons[tag.value] = node;
    }
    FocusNode? target;
    var after = false;
    for (final item in (scope.widget as TagGroup).children) {
      if (item.value == value) after = true;
      final button = buttons[item.value];
      if (button == null) continue;
      target = button;
      if (after) break;
    }
    if (target != null) FocusUtil.requestFocus(target, reason: .keyboard, ensureVisible: true);
  }

  /// 创建保留关闭门禁的按钮。按下和点击都阻止冒泡，不会误触标签主体。
  /// [itemBuilder] 只能装饰传入按钮，例如附加波纹，不应替换其动作。
  @protected
  Widget buildCloseButton({
    Object? child,
    Style? style,
    String? semanticLabel,
    Widget Function(Div item)? itemBuilder,
  }) {
    final button = Div(
      key: _closeKey,
      disabled: closeDisabled,
      event: Button.wrapEvent(onTap: _activateClose),
      semantics: Button.wrapSemantics(disabled: closeDisabled, label: semanticLabel, onTap: _activateClose),
      style: const Style(alignment: .center, widthFactor: 1, heightFactor: 1).merge(style),
      child: child,
    );
    final result = itemBuilder?.call(button) ?? button;
    // 装饰层也属于关闭按钮；按下到达它之后再隔开标签主体。
    if (!closeDisabled) return StopPropagation(child: result);
    if (!interactive || disabled) return result;
    return Div(
      event: .new(onTapDown: (event) => event.stopPropagation(), onTap: (event) => event.stopPropagation()),
      child: result,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.isToggle ? null : CheckboxGroup.maybeOf(context, option: value);
    _group = scope?.widget is TagGroup ? scope : null;
    return buildTag();
  }

  /// 平台只替换内容与外观，复用分组订阅、表单绑定和按钮激活。
  @protected
  Widget buildTag() {
    final local = widget.style?.vars?[Tokens.tag] as TagThemeData?;
    final theme = StyleContext(context).getVar<TagThemeData>(Tokens.tag)?.merge(local) ?? local;
    final base = theme?.style ?? (interactive ? _action : _plain);
    // 单独传 style 仍替换外观。局部 token 只作用于本项，不能吞掉主题或传给嵌套标签。
    final style = widget.style;
    final label = Div(child: widget.label ?? (widget.isToggle ? null : widget.value));
    return buildItem(
      style: local == null ? style ?? base : base.merge(style!.copyWith(vars: {...?style.vars}..remove(Tokens.tag))),
      child: closable
          ? Row(
              mainAxisSize: .min,
              spacing: 6,
              children: [
                Flexible(child: label),
                buildCloseButton(style: theme?.closeStyle, child: widget.closeIcon ?? '×'),
              ],
            )
          : label,
    );
  }

  /// 用已解析的分组状态创建标签热区，集中保留键盘、事件取消和读屏动作。
  @protected
  Div buildItem({Style? style, required Object? child}) {
    final active = _canPress;
    var event = widget.event;
    if (active) {
      final config = EventConfig(
        keyboardActivation: widget.onPressed != null || defaultTargetPlatform.isDesktop ? .button : .space,
      );
      event = (event ?? const Event()).copyWith(onTap: _press, config: config.merge(event?.config));
    }
    return .new(
      disabled: disabled,
      selected: selected,
      focusNode: interactive ? widget.focusNode : null,
      event: event,
      semantics: .new(
        container: true,
        mergeDescendants: !closable,
        button: interactive && !selectable ? true : null,
        enabled: interactive ? !disabled : null,
        toggled: selectable ? selected : null,
        onTap: active ? () => _press(.new(globalPosition: .zero, localPosition: .zero, tapCount: 1)) : null,
      ),
      style: style,
      child: child,
    );
  }
}
