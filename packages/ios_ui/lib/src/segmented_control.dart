import 'package:core_widgets/base_widgets.dart' show ButtonGroup, ButtonGroupItem;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';
import 'glass.dart';

/// 一组互斥的短选项。方向键只移动焦点，空格、回车或点击确认选择。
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

  /// 挂载后聚焦选中项或第一个可用项。
  final bool autofocus;

  /// 分段容器的局部样式。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final dark = vars.isDark;
    final motion = MediaQuery.maybeDisableAnimationsOf(context) != true;
    final glass = modern && !MediaQuery.highContrastOf(context);
    final selected = Color(dark ? 0xff636366 : 0xffffffff);
    return ButtonGroup<T>.single(
      items: items,
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      disabled: disabled,
      autofocus: autofocus,
      block: block,
      inheritTheme: false,
      style: Style(
        padding: .all(modern ? 3 : 2),
        borderRadius: .circular(modern ? 999 : 9),
        bgColor: .new(dark ? 0xff2c2c2e : 0xffefeff0),
      ).merge(style),
      itemStyleBuilder: (_, item) => .new(
        minHeight: modern ? 30 : 28,
        padding: const .symmetric(horizontal: 8, vertical: 4),
        borderRadius: .circular(modern ? 999 : 7),
        fontSize: 13,
        fontWeight: item.selected ? .w600 : .w500,
        color: vars.textColor,
        iconColor: vars.textColor,
        iconSize: 16,
        cursor: item.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
        bgColor: item.selected ? selected : selected.withValues(alpha: 0),
        boxShadow: item.selected ? const [.new(color: .new(0x20000000), blurRadius: 3, offset: .new(0, 1))] : null,
        onTap: glass && item.selected
            ? .new(
                bgColor: selected.withValues(alpha: .5),
                backdropFilter: GlassSurface.fallback,
                boxShadow: GlassSurface.reflections,
              )
            : .new(bgColor: selected.withValues(alpha: .65)),
        onDisabled: const .new(opacity: .38),
        onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
        transition: motion ? const [.field(.bgColor, .new(milliseconds: 140))] : null,
      ),
    );
  }
}
