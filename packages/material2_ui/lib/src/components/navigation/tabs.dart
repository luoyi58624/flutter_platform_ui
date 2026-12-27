import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TabItem, TabItemState, Tabs;

import '../../commons/ripple.dart';
import '../../theme.dart';

/// Material 2 页签。宽屏等分、窄屏滚动与正文生命周期均由基础 Tabs 管理。
class M2Tabs<T> extends StatelessWidget {
  const M2Tabs({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    required this.tabs,
    this.style,
    this.tabStyle,
    this.contentStyle,
    this.keepAlive = true,
    this.disabled = false,
    this.autofocus = false,
  }) : assert(value == null || modelValue == null);

  /// 当前值的初值或双向模型，契约与基础 Tabs 相同，二者互斥。
  final T? value;
  final ValueNotifier<T?>? modelValue;

  /// 用户选择或外部模型变化时通知，不因重排/删除产生额外变化事件。
  final ValueChanged<T?>? onChanged;

  /// 按业务值标识的页签和正文。
  final List<TabItem<T>> tabs;

  /// 容器、页签和正文的局部外观。
  final Style? style, tabStyle, contentStyle;

  /// 是否保留访问过的正文状态，默认开启。
  final bool keepAlive;

  /// 禁用所有页签切换，仍展示原有内容。
  final bool disabled;

  /// 首次展示时聚焦当前可用页签。
  final bool autofocus;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(
    context,
    (context) => Tabs<T>(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      tabs: tabs,
      style: Div.of(context).getVar<Style>(M2Tabs)?.merge(style) ?? style,
      tabStyle: tabStyle,
      contentStyle: contentStyle,
      keepAlive: keepAlive,
      disabled: disabled,
      autofocus: autofocus,
      minTabWidth: 90,
      maxTabWidth: 264,
      minTabHeight: 48,
      tabStyleBuilder: _style,
      tabBuilder: (context, _, row) => row.withRipple(color: Div.of(context).primary, opacity: .12),
    ),
  );

  /// 文字与底部 2 像素指示线共享主色，禁用前景独立弱化而不整体降低透明度。
  Style _style(BuildContext context, TabItemState<T> tab) {
    final vars = Div.of(context);
    final ink = tab.selected ? vars.primary : vars.currentColor.withValues(alpha: .60);
    return Style(
      padding: .symmetric(horizontal: 16),
      fontSize: 14,
      fontWeight: .w500,
      letterSpacing: 1.25,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
      color: ink,
      iconColor: ink,
      border: Border.only(
        borderBottom: BorderSide(borderWidth: 2, borderColor: tab.selected ? vars.primary : Color(0x00000000)),
      ),
      onHover: Style(bgColor: vars.currentColor.withValues(alpha: .04)),
      onFocusVisible: Style(bgColor: vars.currentColor.withValues(alpha: .12)),
      onDisabled: Style(
        color: vars.currentColor.withValues(alpha: .38),
        iconColor: vars.currentColor.withValues(alpha: .38),
        opacity: 1,
      ),
    );
  }
}
