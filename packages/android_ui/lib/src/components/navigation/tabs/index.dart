import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TabIndicator, TabItem, TabItemState, TabsState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';

/// Material 的指示器和溢出控件。用于 [Tokens.tabs]，不向其他平台传开关。
class const AndroidTabsThemeData({
  /// 仅在标题溢出时显示前后滚动按钮。
  final bool showArrows = false,

  /// 是否绘制选中指示器。
  final bool showIndicator = true,
}) extends Style {
  @override
  Style merge(Style? other) => other is AndroidTabsThemeData ? other : super.merge(other);

  @override
  bool operator ==(Object other) =>
      other is AndroidTabsThemeData && showArrows == other.showArrows && showIndicator == other.showIndicator;

  @override
  int get hashCode => Object.hash(showArrows, showIndicator);
}

/// 标题和指示器跟随实际页面进度，翻页、模型与焦点由公共状态管理。
class AndroidTabsState<T> extends TabsState<T> {
  @override
  Style buildTabStyle(BuildContext context, TabItemState<T> tab) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    final ink = Color.lerp(m3 ? vars.iconColor : vars.currentColor.withValues(alpha: .60), vars.primary, tab.progress)!;
    final disabled = vars.currentColor.withValues(alpha: .38);
    return .new(
      padding: .symmetric(horizontal: 16),
      fontSize: 14,
      fontWeight: .w500,
      lineHeight: m3 ? 20 / 14 : null,
      letterSpacing: m3 ? .1 : 1.25,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
      color: ink,
      iconColor: ink,
      border: m3 ? .only(borderBottom: .new(borderWidth: 1, borderColor: vars.dividerColor)) : null,
      onFocusVisible: .new(bgColor: m3 ? ink.withValues(alpha: .10) : vars.currentColor.withValues(alpha: .12)),
      onDisabled: m3 ? const .new(opacity: .38) : .new(color: disabled, iconColor: disabled, opacity: 1),
    );
  }

  @override
  Widget buildTab(BuildContext context, TabItemState<T> tab, Div row) => row.withRipple(
    center: true,
    clipBehavior: .none,
    color: Div.of(context).primary,
    opacity: context.useM3 ? null : .12,
  );

  @override
  TabIndicator? buildIndicator(BuildContext context, TabItem<T> active) {
    if (themeData case AndroidTabsThemeData(showIndicator: false)) return null;
    if (widget.indicator != null) return widget.indicator;
    if ((active.style ?? widget.tabStyle)?.border != null) return null;
    final color = Div.of(context).primary;
    final ink = widget.disabled || active.disabled ? color.withValues(alpha: .38) : color;
    final m3 = context.useM3;
    return (canvas, bounds) {
      final paint = Paint()..color = ink;
      if (!m3) {
        canvas.drawRect(.fromLTWH(bounds.left, bounds.bottom - 2, bounds.width, 2), paint);
        return;
      }
      // M3 短指示器上沿为圆角，下沿与分隔线齐平。
      final width = (bounds.width / 2).clamp(24.0, 72.0);
      final bar = Rect.fromLTWH(bounds.center.dx - width / 2, bounds.bottom - 3, width, 3);
      canvas.drawRRect(.fromRectAndCorners(bar, topLeft: const .circular(3), topRight: const .circular(3)), paint);
    };
  }

  @override
  Widget buildViewport(BuildContext context, Widget viewport) {
    final data = themeData;
    if (data is! AndroidTabsThemeData || !data.showArrows) return viewport;
    final scroll = Scroll.of(context);
    final range = scroll.dimensions.value;
    Widget arrow(bool next) {
      // chevron 字形会自动镜像。滚动期间只在到达或离开边界时更新按钮。
      Widget button(bool disabled) => IconButton(
        icon: next ? Icons.chevron_right : Icons.chevron_left,
        semanticLabel: next ? '向后滚动页签' : '向前滚动页签',
        disabled: disabled,
        onTap: (_) => scroll.animateBy(
          scroll.viewportDimension * (next ? .8 : -.8),
          duration: MediaQuery.maybeDisableAnimationsOf(context) == true ? .zero : widget.animationDuration,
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
