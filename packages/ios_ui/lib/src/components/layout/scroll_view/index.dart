import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../../app/index.dart';
import '../../navigation/navigation_bar/index.dart';
import '../../skin/index.dart';
import '../scrollbar/index.dart';
import '../sliver_refresh/index.dart';

/// 为 core_widgets 的 Scroll 组合可折叠大标题、边缘回弹、iOS 滚动条和下拉刷新。
/// 建议作为 CupertinoPageScaffold 的正文使用，不必再指定外部导航栏。
class CupertinoScrollView extends StatelessWidget {
  /// [children] 可以混用普通组件和 VirtualList。只在提供 largeTitle 时安装顶栏。
  const CupertinoScrollView({
    super.key,
    required this.children,
    this.scrollKey,
    this.largeTitle,
    this.leading,
    this.trailing,
    this.automaticallyImplyLeading = true,
    this.padding = .zero,
    this.spacing = 0,
    this.onRefresh,
    this.refreshTriggerDistance = 100,
    this.showScrollbar = true,
    this.primary,
    this.restorationId,
    this.keyboardDismissBehavior,
  }) : assert(refreshTriggerDistance > 0),
       assert(spacing >= 0);

  /// 正文内容，在同一滚动区域内按需布局。
  final List<Widget> children;

  /// 访问 ScrollState，用来滚至起点、主动刷新或订阅滚动位置。
  final GlobalKey<ScrollState>? scrollKey;

  /// 列表顶部的大标题，滚动后切换为居中标题。
  final Object? largeTitle;

  /// 导航栏起始和结束侧的操作。
  final Widget? leading, trailing;

  /// 是否按路由自动补返回按钮。
  final bool automaticallyImplyLeading;

  /// 滚动内容的内边距和间距。
  final EdgeInsets padding;
  final double spacing;

  /// 超过触发距离后松手执行。完成或抛出异常后自动收起。
  final Future<void> Function()? onRefresh;

  /// 下拉至可刷新状态所需的距离。
  final double refreshTriggerDistance;

  /// 长按后可拖动的浮动滚动条。
  final bool showScrollbar;

  /// 可选的主滚动区、状态恢复和键盘策略。
  final bool? primary;
  final String? restorationId;
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  @override
  Widget build(BuildContext context) {
    CupertinoComponents.of(context);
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
                  CupertinoNavigationBar(
                    ignoreStatusBar: true,
                    automaticallyImplyLeading: automaticallyImplyLeading,
                    leading: leading,
                    middle: ValueListenableBuilder(
                      valueListenable: scroll.offsetListenable,
                      builder: (context, offset, _) => _InlineTitle(title, (offset - padding.top) / extent),
                    ),
                    trailing: trailing,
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
/// [SliverToBoxAdapter]；如需与 Sheet 接力或混排 core_widgets 虚拟列表，请用 [CupertinoScrollView]。
class CupertinoSliverScrollView extends ScrollView {
  /// 可传入外部 [controller]，或按 [primary] 规则继承宿主的滚动控制器。
  const CupertinoSliverScrollView({
    super.key,
    required this.slivers,
    this.refreshControl,
    this.navigationBar,
    this.showScrollbar = true,
    super.controller,
    super.primary,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.scrollCacheExtent,
    super.semanticChildCount,
    super.clipBehavior,
  }) : super(
         physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
         scrollBehavior: showScrollbar ? const _SliverScrollBehavior(true) : const _SliverScrollBehavior(false),
       );

  /// 正文 Sliver，不要重复传入顶部刷新控件或导航栏。
  final List<Widget> slivers;

  /// 在内容不足一屏时也能通过下拉启动。
  final CupertinoSliverRefreshControl? refreshControl;

  /// 可选的折叠大标题和吸顶栏。
  final CupertinoSliverNavigationBar? navigationBar;

  /// 默认在滚动时短暂显示。使用自定义外层滚动条时请关闭。
  final bool showScrollbar;

  @override
  List<Widget> buildSlivers(BuildContext context) => [?refreshControl, ?navigationBar, ...slivers];
}

/// 从 Scrollable 取得实际生效的控制器，避免主控制器、私有回退控制器和滑块各自定位。
class _SliverScrollBehavior extends CupertinoScrollBehavior {
  const _SliverScrollBehavior(this.visible);
  final bool visible;

  // 运行时切换时，Scrollable 需要重新读取装饰配置，不能仅更换委托实例。
  @override
  bool shouldNotify(ScrollBehavior oldDelegate) =>
      oldDelegate is! _SliverScrollBehavior || visible != oldDelegate.visible;

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) =>
      visible ? CupertinoScrollbar(controller: details.controller, child: child) : child;
}

/// [CupertinoSliverScrollView] 等 Sliver 视口用的吸顶导航栏。标题移出视口时，居中标题逐渐显现。
class CupertinoSliverNavigationBar extends StatelessWidget {
  /// 把它放在 slivers 中。已有 SafeArea 时传入 ignoreStatusBar。
  const CupertinoSliverNavigationBar({
    super.key,
    required this.largeTitle,
    this.middle,
    this.leading,
    this.trailing,
    this.automaticallyImplyLeading = true,
    this.ignoreStatusBar = false,
    this.pinned = true,
    this.backgroundColor,
  });

  /// 展开时的大标题和折叠后使用的标题。
  final Object largeTitle;
  final Object? middle;

  /// 导航按钮和尾部操作。
  final Widget? leading, trailing;

  /// 是否自动推断返回按钮、忽略状态栏或保持吸顶。
  final bool automaticallyImplyLeading, ignoreStatusBar, pinned;

  /// 自定义顶栏背景色。
  final Color? backgroundColor;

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

class _PinnedHeader extends SliverPersistentHeaderDelegate {
  _PinnedHeader(this.config, this.minExtent, this.extra);
  final CupertinoSliverNavigationBar config;
  final double extra;

  @override
  final double minExtent;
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
            child: CupertinoNavigationBar(
              automaticallyImplyLeading: config.automaticallyImplyLeading,
              ignoreStatusBar: config.ignoreStatusBar,
              leading: config.leading,
              trailing: config.trailing,
              middle: _InlineTitle(config.middle ?? config.largeTitle, progress),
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

class _LargeTitle extends StatelessWidget {
  const _LargeTitle(this.title);
  final Object title;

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
    ).merge(CupertinoTheme.of(context).textTheme.navLargeTitleTextStyle),
    semantics: const .new(properties: .new(header: true)),
    child: title,
  );
}

class _InlineTitle extends StatelessWidget {
  const _InlineTitle(this.title, this.progress);
  final Object title;
  final double progress;

  @override
  Widget build(BuildContext context) => progress <= .58
      ? const SizedBox.shrink()
      : Div(
          style: .new(opacity: ((progress - .58) / .42).clamp(0.0, 1.0), maxLines: 1, textOverflow: .ellipsis),
          child: title,
        );
}
