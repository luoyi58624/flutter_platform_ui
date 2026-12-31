import 'package:core_widgets/base_widgets.dart' show ButtonGroup, ButtonGroupItem, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';
import '../../skin/selection/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 一组互斥的短选项。方向键只移动焦点，空格、回车或点击确认选择。
/// 按住后可在分段间滑选，默认移出后也继续跟随，抬起时才提交最终选项。
class CupertinoSegmentedControl<T extends Object> extends StatelessWidget {
  /// 默认等分可用宽度；没有宽度约束时随内容收缩。
  const CupertinoSegmentedControl({
    super.key,
    required this.items,
    this.value,
    this.modelValue,
    this.onChanged,
    this.disabled = false,
    this.block = true,
    this.followFinger = true,
    this.autofocus = false,
    this.style,
  }) : assert(value == null || modelValue == null);

  /// 每项使用唯一的业务值，可单独禁用。纯图标项请填写读屏名称。
  final List<ButtonGroupItem<T>> items;

  /// 初选值；未传入时允许尚未选择。重复激活当前项不会清空选择。
  final T? value;

  /// 双向绑定，与 [value] 二选一。写入 null 可从外部清空选择。
  final ValueNotifier<T?>? modelValue;

  /// 选中值发生变化时调用。
  final ValueChanged<T?>? onChanged;

  /// 禁用整个控件，保留当前选择。
  final bool disabled;

  /// 横向等分可用宽度。设为 false 时，各项宽度由内容决定。
  final bool block;

  /// 默认按住移出后仍按横坐标跟随，松手才提交。需要移出取消时设为 false。
  /// 两种模式都不能激活禁用项，系统取消也不会更改选中值。
  final bool followFinger;

  /// 挂载后聚焦选中项或第一个可用项。
  final bool autofocus;

  /// 分段容器的局部样式。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final dark = vars.isDark;
    final appearance = skin.liquid ? _ios26 : _ios18;
    final transition = skin.selectionTransition(context);
    final pressed = appearance.pressed(animated: transition != null);
    return Div(
      style: Style(
        padding: .all(appearance.inset),
        borderRadius: .circular(appearance.radius),
        bgColor: .new(dark ? 0xff2c2c2e : 0xffefeff0),
      ).merge(style),
      child: GlassSelection(
        skin: skin,
        followFinger: followFinger,
        allowMouseDrag: true,
        child: ButtonGroup<T>.single(
          items: items,
          value: value,
          modelValue: modelValue,
          onChanged: onChanged,
          disabled: disabled,
          autofocus: autofocus,
          block: block,
          inheritTheme: false,
          itemBuilder: (_, _, row) => GlassSelection.item(row),
          itemStyleBuilder: (_, item) => .new(
            minHeight: appearance.minHeight,
            alignment: .center,
            widthFactor: 1,
            heightFactor: 1,
            userSelect: .none,
            padding: const .symmetric(horizontal: 8, vertical: 4),
            borderRadius: .circular(appearance.itemRadius),
            fontSize: 13,
            fontWeight: item.selected ? .w600 : .w500,
            color: vars.textColor,
            iconColor: vars.textColor,
            iconSize: 16,
            cursor: item.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
            onTap: pressed,
            onDisabled: const .new(opacity: .38),
            onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
            transition: transition,
          ),
        ),
      ),
    );
  }
}
