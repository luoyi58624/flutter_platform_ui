import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show AppBar, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../../app/index.dart';
import '../../skin/index.dart';
import '../scrollbar/index.dart' as ios;
import '../sliver_refresh/index.dart';

/// 为 core_widgets 的 Scroll 组合可折叠大标题、边缘回弹、iOS 滚动条和下拉刷新。
/// 建议作为 Scaffold 的正文使用，不必再指定外部导航栏。
///
/// [children] 可以混用普通组件和 VirtualList。只在提供 largeTitle 时安装顶栏。
class const IosScrollView({
  super.key,

  /// 正文内容，在同一滚动区域内按需布局。
  required final List<Widget> children,

  /// 访问 ScrollState，用来滚至起点、主动刷新或订阅滚动位置。
  final GlobalKey<ScrollState>? scrollKey,

  /// 列表顶部的大标题，滚动后切换为居中标题。
  final Object? largeTitle,

  /// 导航栏起始和结束侧的操作。
  final Widget? leading,
  final Widget? trailing,

  /// 是否按路由自动补返回按钮。
  final bool automaticallyImplyLeading = true,

  /// 滚动内容的内边距和间距。
  final EdgeInsets padding = .zero,
  final double spacing = 0,

  /// 超过触发距离后松手执行。完成或抛出异常后自动收起。
  final Future<void> Function()? onRefresh,

  /// 下拉至可刷新状态所需的距离。
  final double refreshTriggerDistance = 100,

  /// 长按后可拖动的浮动滚动条。
  final bool showScrollbar = true,

  /// 可选的主滚动区、状态恢复和键盘策略。
  final bool? primary,
  final String? restorationId,
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior,
}) extends StatelessWidget {
  this : assert(refreshTriggerDistance > 0), assert(spacing >= 0);

  @override
  Widget build(BuildContext context) {
    IosComponents.of(context);
    final title = largeTitle;
    final extent = _LargeTitle.extentOf(context);
    return Scroll(
      key: scrollKey,
      physics: .bounce,
      primary: primary,
      padding: padding,
      spacing: spacing,
      restorationId: restorationId,
      keyboardDismissBehavior: keyboardDismissBehavior,
      onRefresh: onRefresh,
      refresher: IosRefresher(triggerExtent: refreshTriggerDistance),
      scrollbar: showScrollbar ? const IosScrollbar() : const NoScrollbar(),
      builder: title == null
          ? null
          : (context, viewport) {
              final scroll = Scroll.of(context);
              return Column(
                children: [
                  AppBar.buildToolbar(
                    ignoreStatusBar: true,
                    automaticallyImplyLeading: automaticallyImplyLeading,
                    leading: leading,
                    title: ValueListenableBuilder(
                      valueListenable: scroll.offsetListenable,
                      builder: (context, offset, _) => _InlineTitle(title, (offset - padding.top) / extent),
                    ),
                    actions: [?trailing],
                  ),
                  Expanded(child: viewport),
                ],
              );
            },
      children: [if (title != null) _LargeTitle(title), ...children],
    );
  }
}

/// 正向的竖直 Sliver 视口，支持短列表回弹、下拉刷新和可拖动的 iOS 滚动条。
///
/// 刷新控件始终位于吸顶栏之前，二者与正文共享同一个滚动位置。普通盒子请放入
/// [SliverToBoxAdapter]；如需与 Sheet 接力或混排 core_widgets 虚拟列表，请用 [IosScrollView]。
///
/// 可传入外部 [controller]，或按 [primary] 规则继承宿主的滚动控制器。
class const IosSliverScrollView({
  super.key,

  /// 正文 Sliver，不要重复传入顶部刷新控件或导航栏。
  required final List<Widget> slivers,

  /// 在内容不足一屏时也能通过下拉启动。
  final IosSliverRefreshControl? refreshControl,

  /// 可选的折叠大标题和吸顶栏。
  final IosSliverNavigationBar? navigationBar,

  /// 默认在滚动时短暂显示。使用自定义外层滚动条时请关闭。
  final bool showScrollbar = true,
  super.controller,
  super.primary,
  super.keyboardDismissBehavior,
  super.restorationId,
  super.scrollCacheExtent,
  super.semanticChildCount,
  super.clipBehavior,
}) extends ScrollView {
  this
    : super(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        scrollBehavior: showScrollbar ? const _SliverScrollBehavior(true) : const _SliverScrollBehavior(false),
      );

  @override
  List<Widget> buildSlivers(BuildContext context) => [?refreshControl, ?navigationBar, ...slivers];
}

/// 从 Scrollable 取得实际生效的控制器，避免主控制器、私有回退控制器和滑块各自定位。
class const _SliverScrollBehavior(final bool visible) extends IosScrollBehavior {
  // 运行时切换时，Scrollable 需要重新读取装饰配置，不能仅更换委托实例。
  @override
  bool shouldNotify(ScrollBehavior oldDelegate) =>
      oldDelegate is! _SliverScrollBehavior || visible != oldDelegate.visible;

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) =>
      visible ? ios.IosScrollbar(controller: details.controller, child: child) : child;
}

/// [IosSliverScrollView] 等 Sliver 视口用的吸顶导航栏。标题移出视口时，居中标题逐渐显现。
///
/// 把它放在 slivers 中。已有 SafeArea 时传入 ignoreStatusBar。
class const IosSliverNavigationBar({
  super.key,

  /// 展开时的大标题和折叠后使用的标题。
  required final Object largeTitle,
  final Object? middle,

  /// 导航按钮和尾部操作。
  final Widget? leading,
  final Widget? trailing,

  /// 是否自动推断返回按钮、忽略状态栏或保持吸顶。
  final bool automaticallyImplyLeading = true,
  final bool ignoreStatusBar = false,
  final bool pinned = true,

  /// 自定义顶栏背景色。
  final Color? backgroundColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final safe = ignoreStatusBar ? 0.0 : MediaQuery.paddingOf(context).top;
    return SliverPersistentHeader(
      pinned: pinned,
      delegate: _PinnedHeader(this, skin.navigationHeight + safe, _LargeTitle.extentOf(context)),
    );
  }
}

class _PinnedHeader(final IosSliverNavigationBar config, @override final double minExtent, final double extra)
    extends SliverPersistentHeaderDelegate {
  @override
  double get maxExtent => minExtent + extra;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final progress = (shrinkOffset / extra).clamp(0.0, 1.0);
    return Div(
      style: .new(bgColor: config.backgroundColor ?? Div.of(context).bgColor, clipBehavior: .hardEdge),
      child: Stack(
        fit: .expand,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: extra,
            child: ExcludeSemantics(
              excluding: progress > .6,
              child: Div(
                style: .new(opacity: (1 - progress * 1.45).clamp(0.0, 1.0)),
                child: _LargeTitle(config.largeTitle),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: minExtent,
            child: AppBar.buildToolbar(
              automaticallyImplyLeading: config.automaticallyImplyLeading,
              ignoreStatusBar: config.ignoreStatusBar,
              leading: config.leading,
              actions: [?config.trailing],
              title: _InlineTitle(config.middle ?? config.largeTitle, progress),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_PinnedHeader oldDelegate) =>
      config != oldDelegate.config || minExtent != oldDelegate.minExtent || extra != oldDelegate.extra;
}

class const _LargeTitle(final Object title) extends StatelessWidget {
  /// 动态字体放大时同步增加标题行高度，避免裁掉基线。
  static double extentOf(BuildContext context) => math.max(54.0, MediaQuery.textScalerOf(context).scale(34) * 1.35 + 8);

  @override
  Widget build(BuildContext context) => Div(
    style: Style(
      height: extentOf(context),
      padding: const .symmetric(horizontal: 16),
      alignment: Directionality.of(context) == .ltr ? .centerLeft : .centerRight,
      fontSize: 34,
      fontWeight: .w700,
      maxLines: 1,
      textOverflow: .ellipsis,
    ).merge(IosTheme.of(context).textTheme.navLargeTitleTextStyle),
    semantics: const .new(properties: .new(header: true)),
    child: title,
  );
}

class const _InlineTitle(final Object title, final double progress) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => progress <= .58
      ? const SizedBox.shrink()
      : Div(
          style: .new(opacity: ((progress - .58) / .42).clamp(0.0, 1.0), maxLines: 1, textOverflow: .ellipsis),
          child: title,
        );
}
