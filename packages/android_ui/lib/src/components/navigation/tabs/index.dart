import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart'
    show TabBuilder, TabIndicator, TabItem, TabItemState, TabStyleBuilder, Tabs;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';
import '../../basic/icon_button/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 页签。宽屏等分、窄屏滚动与正文生命周期均由基础 Tabs 管理。
///
/// 使用 [TabItem.child] 直接显示正文，或通过 [controller] 和外部 PageView 共用一个 PageDriver。
/// 后者按页面的实际滑动进度移动指示条，不需要手动同步两个回调。
class AndroidTabs<T> extends Tabs<T> {
  const AndroidTabs({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required super.tabs,
    super.controller,
    super.centerActive,
    super.equalWidth,
    super.alignment,
    super.minTabWidth = 90,
    super.maxTabWidth = 264,
    super.minTabHeight = 48,
    super.animationDuration,
    super.indicator,
    this.showArrows = false,
    this.showIndicator = true,
    super.style,
    super.tabStyle,
    super.contentStyle,
    super.keepAlive,
    super.disabled,
    super.autofocus,
  });

  /// 标题溢出时显示前后滚动按钮。只翻动标题栏，不切换页面。
  final bool showArrows;

  /// 显示底部指示器。传入 [indicator] 可自行绘制。
  final bool showIndicator;

  @override
  TabStyleBuilder<T> get tabStyleBuilder =>
      (context, tab) => context.useM3 ? _m3Style(context, tab) : _style(context, tab);

  @override
  TabBuilder<T> get tabBuilder =>
      (context, tab, row) => row.withRipple(
        center: true,
        clipBehavior: .none,
        color: Div.of(context).primary,
        opacity: context.useM3 ? null : .12,
      );

  @override
  TabIndicator? buildIndicator(BuildContext context, TabItem<T> active) {
    if (!showIndicator) return null;
    if (indicator != null) return indicator;
    if ((active.style ?? tabStyle)?.border != null) return null;
    final color = Div.of(context).primary;
    final ink = disabled || active.disabled ? color.withValues(alpha: .38) : color;
    return context.useM3 ? _m3Indicator(ink) : _m2Indicator(ink);
  }

  @override
  Widget buildViewport(BuildContext context, Widget viewport) {
    if (!showArrows) return viewport;
    final scroll = Scroll.of(context);
    final range = scroll.dimensions.value;
    Widget arrow(bool next) {
      // chevron 字形会自动镜像。滚动期间只在到达或离开边界时更新按钮。
      Widget button(bool disabled) => AndroidIconButton(
        icon: next ? Icons.chevron_right : Icons.chevron_left,
        semanticLabel: next ? '向后滚动页签' : '向前滚动页签',
        disabled: disabled,
        onTap: (_) => scroll.animateBy(
          scroll.viewportDimension * (next ? .8 : -.8),
          duration: MediaQuery.maybeDisableAnimationsOf(context) == true ? .zero : animationDuration,
        ),
      );
      late final enabled = button(false);
      late final disabled = button(true);
      return ValueListenableBuilder(
        valueListenable: scroll.offsetListenable,
        builder: (_, _, _) => (next ? scroll.extentAfter : scroll.extentBefore) < .5 ? disabled : enabled,
      );
    }

    return LayoutBuilder(
      builder: (_, box) {
        // 用完整栏宽判断溢出，不能把箭头自己占的宽度算进内容。
        final overflow = range != null && range.viewport + range.max - range.min > box.maxWidth + .5;
        if (!overflow || box.maxWidth < 96 + minTabWidth) return viewport;
        return Row(
          children: [
            arrow(false),
            Expanded(child: viewport),
            arrow(true),
          ],
        );
      },
    );
  }
}
