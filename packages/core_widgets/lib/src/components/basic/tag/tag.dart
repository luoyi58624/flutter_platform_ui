import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../app/index.dart' show Components, Tokens;
import '../../forms/checkbox/index.dart' show CheckboxGroup, CheckboxGroupScope;
import '../../forms/form/index.dart' show FormModelValueMixin;
import '../button/button.dart' show Button;
import 'tag_group.dart' show TagGroup;

part 'style.dart';
part 'state.dart';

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
  }) : isToggle = true,
       super(value: value, modelValue: modelValue);

  /// 标签文字、图标或自定义内容。
  final Object? label;

  /// 可替换的关闭标记。
  final Object? closeIcon;

  /// 替换基础标签外观，支持 [Style.onSelected] 和 [Style.onDisabled]。
  final Style? style;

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
  // ignore: no_logic_in_create_state
  TagState createState() => Components.instance.createTagState();
}
