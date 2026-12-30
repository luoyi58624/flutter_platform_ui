import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../forms/checkbox/index.dart' show CheckboxGroup, CheckboxGroupScope;
import '../../forms/form/index.dart' show FormModelValueMixin;
import '../button.dart' show Button;
import 'tag_group.dart' show TagGroup;

/// [Tokens.tag]：标签的主体和删除按钮分别继承样式。
@immutable
class const TagThemeData({
  /// 标签表面。
  final Style? style,

  /// 删除按钮。
  final Style? closeStyle,
}) implements ElMergeModel<TagThemeData> {
  @override
  TagThemeData merge(TagThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          closeStyle: closeStyle?.merge(other.closeStyle) ?? other.closeStyle,
        );
}

/// 组合标签外观。用 [TagState.buildItem] 与 [TagState.buildCloseButton] 保留基础交互入口。
typedef TagBuilder = Widget Function(BuildContext context, TagState state);

/// 普通标签在 [TagGroup] 内充当选项，组外可通过 [onPressed] 作为按钮使用。
class Tag extends ModelValue<Object> {
  /// 默认用 [label] 作为组内值。自定义内容可通过 [value] 指定稳定的业务值。
  const Tag({
    super.key,
    Object? value,
    this.label,
    this.closable = false,
    this.closeIcon,
    this.onClose,
    this.disabled = false,
    this.focusNode,
    this.onPressed,
    this.event,
    this.style,
    this.builder,
  }) : assert(value != null || label != null, '标签必须提供 value 或 label'),
       isToggle = false,
       _onChanged = null,
       super(value: value ?? label);

  /// 独立布尔标签，不参与分组。未显式绑定时沿用所在表单项的值。
  const Tag.toggle({
    super.key,
    bool? value,
    ValueNotifier<bool>? modelValue,
    this._onChanged,
    this.label,
    this.closable = false,
    this.closeIcon,
    this.onClose,
    this.disabled = false,
    this.focusNode,
    this.onPressed,
    this.event,
    this.style,
    this.builder,
  }) : isToggle = true,
       super(value: value, modelValue: modelValue);

  /// 标签文字、图标或自定义内容。
  final Object? label;

  /// 可替换的关闭标记。
  final Object? closeIcon;

  /// 替换基础标签外观，支持 [Style.onSelected] 和 [Style.onDisabled]。
  final Style? style;

  /// 局部外观构建器；分组和表单模型仍由 [TagState] 管理。
  /// 未提供时使用 [label] 和 [style] 构建基础标签。
  final TagBuilder? builder;

  /// 是否禁用主体和关闭按钮。
  final bool disabled;

  /// 交互标签的焦点节点。
  final FocusNode? focusNode;

  /// 在默认激活前处理事件，onTap 可通过 preventDefault 取消切换和按压回调。
  final Event? event;

  /// 独立布尔模式不参与分组选择。
  final bool isToggle;
  final ValueChanged<bool>? _onChanged;

  /// 独立标签的关闭按钮。组内由 [TagGroup.closable] 统一控制。
  final bool closable;

  /// 关闭后通知，独立标签由调用方负责移除。
  final VoidCallback? onClose;

  /// 用户激活主体后触发。可选标签先更新选择，关闭和编程切换不会触发此回调。
  final VoidCallback? onPressed;

  @override
  ValueChanged<Object>? get onChanged {
    final callback = _onChanged;
    return callback == null ? null : (next) => callback(next as bool);
  }

  @override
  TagState createState() => TagState();
}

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

  CheckboxGroupScope? _group;

  /// 关闭模式由标签组统一决定，组外使用实例设置。
  bool get closable => (_group?.widget as TagGroup?)?.closable ?? widget.closable;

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

  /// 指针、键盘和辅助技术共用同一激活入口。
  void press() {
    if (!interactive || disabled || _removed) return;
    if (selectable) toggle();
    widget.onPressed?.call();
  }

  set selected(bool next) {
    if (!selectable || disabled || next == selected) return;
    if (widget.isToggle) {
      setValue(next);
    } else if (next) {
      _group!.addElement(value);
    } else {
      _group!.removeElement(value);
    }
  }

  /// 仅切换选择，不执行主体的按下回调。
  void toggle() => selected = !selected;

  /// 关闭组内标签会更新列表。独立标签仅发出关闭通知。
  void close() {
    if (!closable || closeDisabled || _removed) return;
    _group?.removeElement(value);
    widget.onClose?.call();
  }

  void _press(TapEventDetails event) {
    widget.event?.onTap?.call(event);
    if (!event.defaultPrevented) press();
  }

  static const _closeKey = ValueKey(#tagClose);

  // 仅在没有自定义外观时使用。静态标签不显示可点击的指针和悬停反馈。
  static const _plain = Style(
    padding: .symmetric(horizontal: 12, vertical: 6),
    borderRadius: .all(.circular(16)),
    bgColor: .new(0xfff4f7fc),
    color: .new(0xff344563),
    border: .all(borderColor: .new(0xffc2cddd)),
    onDisabled: .new(opacity: .45),
  );
  static final _action = _plain.merge(
    const .new(
      cursor: SystemMouseCursors.click,
      userSelect: .none,
      onHover: .new(border: .all(borderColor: .new(0xff2861dd))),
      onTap: .new(opacity: .8),
      onSelected: .new(
        bgColor: .new(0xff2861dd),
        color: .new(0xffffffff),
        border: .all(borderColor: .new(0xff2861dd)),
      ),
      onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 2, outlineColor: .new(0xff2861dd))),
      onDisabled: .new(cursor: SystemMouseCursors.forbidden),
    ),
  );

  /// 只在键盘实际移除标签后接力。按声明顺序优先下一枚，末项退回上一枚；
  /// 用户在回调里指定的焦点、数量下限和禁用项优先于自动移焦。
  void _activateClose(TapEventDetails event) {
    event.stopPropagation();
    if (event.defaultPrevented || _removed) return;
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
  Widget buildCloseButton({
    Object? child,
    Style? style,
    String? semanticLabel,
    Widget Function(Button item)? itemBuilder,
  }) {
    final button = Button(
      key: _closeKey,
      inheritTheme: false,
      disabled: closeDisabled,
      style: style ?? const .new(),
      semanticLabel: semanticLabel,
      onTap: _activateClose,
      child: child,
    );
    final result = itemBuilder?.call(button) ?? button;
    // 装饰层也属于关闭按钮；按下到达它之后再隔开标签主体。
    if (!closeDisabled) return StopPropagation(child: result);
    if (!interactive || disabled) return result;
    return Div(
      event: Event(onTapDown: (event) => event.stopPropagation(), onTap: (event) => event.stopPropagation()),
      child: result,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.isToggle ? null : CheckboxGroup.maybeOf(context, option: value);
    _group = scope?.widget is TagGroup ? scope : null;
    final builder = widget.builder;
    if (builder != null) return builder(context, this);
    final theme = widget.style == null || closable ? StyleContext(context).getVar<TagThemeData>(Tokens.tag) : null;
    final label = Div(child: widget.label ?? (widget.isToggle ? null : widget.value));
    return buildItem(
      context,
      style: widget.style ?? theme?.style ?? (interactive ? _action : _plain),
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
  /// 在 [TagBuilder] 中调用；[style] 与 [child] 只决定外观，不接管值模型。
  Div buildItem(BuildContext context, {Style? style, required Object? child}) {
    final active = interactive && !disabled;
    var event = widget.event;
    if (active) {
      final config = EventConfig(
        keyboardActivation: widget.onPressed != null || defaultTargetPlatform.isDesktop ? .button : .space,
      );
      event = (event ?? const Event()).copyWith(onTap: _press, config: config.merge(event?.config));
    }
    return Div(
      disabled: disabled,
      selected: selected,
      focusNode: interactive ? widget.focusNode : null,
      event: event,
      semantics: Semantics(
        container: true,
        mergeDescendants: !closable,
        button: interactive && !selectable ? true : null,
        enabled: interactive ? !disabled : null,
        toggled: selectable ? selected : null,
        onTap: active
            ? () => _press(TapEventDetails(globalPosition: Offset.zero, localPosition: Offset.zero, tapCount: 1))
            : null,
      ),
      style: style,
      child: child,
    );
  }
}
