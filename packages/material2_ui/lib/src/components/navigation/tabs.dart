import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TabBuilder, TabItemState, TabStyleBuilder, Tabs;

import '../../commons/ripple.dart';

/// Material 2 页签。宽屏等分、窄屏滚动与正文生命周期均由基础 Tabs 管理。
class M2Tabs<T> extends Tabs<T> {
  const M2Tabs({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required super.tabs,
    super.style,
    super.tabStyle,
    super.contentStyle,
    super.keepAlive,
    super.disabled,
    super.autofocus,
  }) : super(minTabWidth: 90, maxTabWidth: 264, minTabHeight: 48);

  @override
  TabStyleBuilder<T> get tabStyleBuilder => _style;

  @override
  TabBuilder<T> get tabBuilder =>
      (context, _, row) => row.withRipple(color: Div.of(context).primary, opacity: .12);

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
      border: .only(borderBottom: .new(borderWidth: 2, borderColor: tab.selected ? vars.primary : Color(0x00000000))),
      onFocusVisible: .new(bgColor: vars.currentColor.withValues(alpha: .12)),
      onDisabled: .new(
        color: vars.currentColor.withValues(alpha: .38),
        iconColor: vars.currentColor.withValues(alpha: .38),
        opacity: 1,
      ),
    );
  }
}
