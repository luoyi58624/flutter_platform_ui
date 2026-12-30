import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../foundation/toggle.dart';

/// 构建复选标记。checked 为 null 表示半选，可通过 [Div.of] 读取交互状态。
typedef CheckboxBuilder = Widget Function(BuildContext context, bool? checked);

/// 独立的布尔复选框，不自动绑定分组或表单。
class const Checkbox({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 受控模式只向 onChanged 发出请求，勾选结果由分组或其他宿主通过 value 回传。
  /// 不提前改本地值，避免同一帧内拒绝请求或连续改选时留下错误的标记。
  final bool grouped = false,

  /// 禁止交互和聚焦，不改变选中状态。
  final bool disabled = false,

  /// 由调用方控制半选外观，不改变布尔值。激活半选项表示确认选中。
  final bool indeterminate = false,

  /// 标记旁的文字或内容，和方框共用点击、焦点与读屏区域。
  final Object? label,

  /// 无文字复选框的读屏名称，不影响选中、半选和禁用语义。
  final String? semanticLabel,

  /// 附加交互配置。onTap 在切换前执行，可阻止冒泡或用 preventDefault 取消切换。
  final Event? event,

  /// 交互区域的样式，支持 [Style.onSelected] 等状态变体。
  final Style? style,

  /// 由调用方管理的焦点节点。
  final FocusNode? focusNode,

  /// 装饰已配置交互和语义的视图，必须保留传入视图的点击与键盘逻辑。
  final Widget Function(Div item)? itemBuilder,

  /// 替换默认复选标记。只传 [style] 时保留纯样式绘制。
  final CheckboxBuilder? builder,
}) extends ModelValue<bool> {
  @override
  State<Checkbox> createState() => _CheckboxState();
}

class _CheckboxState extends ToggleState<Checkbox> {
  @override
  Event get toggleEvent {
    final base = super.toggleEvent;
    final extra = widget.event;
    if (extra == null) return base;
    final merged = base.merge(extra);
    if (extra.onTap == null) return merged;
    return merged.copyWith(
      onTap: (event) {
        extra.onTap!(event);
        base.onTap!(event);
      },
    );
  }

  @override
  void didUpdateWidget(covariant Checkbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 独立模式内的点击可能已改变本地值，此时两个 widget.value 仍然相同。
    if (widget.grouped && !oldWidget.grouped) receiveValue(widget.value ?? false);
  }

  @override
  void toggle() {
    if (widget.disabled) return;
    if (widget.grouped) {
      notifyChanged(widget.indeterminate || !value);
      return;
    }
    // 底层值已是 true 时仍需通知调用方解除半选。
    if (widget.indeterminate && value) {
      notifyChanged(true);
    } else {
      setValue(!value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final checked = widget.indeterminate ? null : value;
    final builder = widget.builder;
    final showMark = builder == null && (widget.style == null || widget.label != null);
    final item = buildToggle(
      focusNode: widget.focusNode,
      style: widget.style ?? StyleContext(context).getStyle(Tokens.checkbox),
      disabled: widget.disabled,
      semantics: Semantics(
        container: widget.semanticLabel != null,
        mergeDescendants: true,
        properties: SemanticsProperties(
          label: widget.semanticLabel,
          enabled: !widget.disabled,
          checked: checked ?? false,
          mixed: widget.indeterminate,
          onTap: widget.disabled ? null : toggle,
        ),
      ),
      builder: builder == null ? null : (context) => builder(context, checked),
      label: widget.label,
      indicator: !showMark
          ? null
          : Div(
              style: .new(
                width: 18,
                height: 18,
                alignment: .center,
                borderRadius: const .all(.circular(4)),
                border: checked == false ? const .all(borderWidth: 1.5, borderColor: .new(0xff78869b)) : null,
                bgColor: checked == false ? null : const .new(0xff2861dd),
                iconSize: 14,
                iconColor: const .new(0xffffffff),
              ),
              child: switch (checked) {
                false => null,
                true => PlatformIcons.current.check,
                null => PlatformIcons.current.remove,
              },
            ),
    );
    return widget.itemBuilder?.call(item) ?? item;
  }
}
