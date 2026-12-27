part of 'index.dart';

/// 构建顶栏返回按钮。全屏对话框的 [close] 为 true，应显示关闭图标。
/// 直接把 [onTap] 传给按钮即可，路由退出由 [AppBar] 处理。
typedef BackButtonBuilder = Widget Function(
  BuildContext context, {
  required bool close,
  required EventHandler<TapEventDetails> onTap,
});

/// 处理顶部安全区、系统图标明暗和正文滚动状态，不规定导航内容的布局。
///
/// 常规导航布局可用 [buildToolbar]，也可将任意组件直接传给 [child]：
/// ```dart
/// class TitleBar extends AppBar {
///   TitleBar(Widget title, {super.key})
///     : super(style: const Style(height: 44), child: NavigationToolbar(middle: title));
/// }
/// ```
class const AppBar({
  super.key,

  /// 背景延伸到状态栏。数值高度不含顶部安全区，未指定高度时由内容决定。
  final Style? style,

  /// 本页纵向正文滚离顶部时叠加的样式。未设置时不监听滚动。
  final Style? scrolledUnderStyle,

  /// 只叠加在顶部状态栏区域的颜色，不改变工具栏底色和内容高度。
  final Color? statusBarScrim,

  /// 是否忽略系统状态栏。为 true 时仅保留工具栏自身高度，不管理状态栏外观。
  final bool ignoreStatusBar = false,

  /// 位于状态栏下方的内容。
  required final Widget child,
}) extends StatefulWidget {
  /// 组装带标题语义的单行工具栏。显式 [leading] 优先；未指定且 [automaticallyImplyLeading]
  /// 为 true 时，仅在可退出的路由上调用 [backButtonBuilder]，默认使用文本箭头。
  static Widget buildToolbar(
    BuildContext context, {
    Widget? leading,
    bool automaticallyImplyLeading = true,
    BackButtonBuilder? backButtonBuilder,
    Object? title,
    List<Widget> actions = const [],
    bool centerTitle = false,
    double middleSpacing = NavigationToolbar.kMiddleSpacing,
  }) {
    if (leading == null && automaticallyImplyLeading) {
      final route = ModalRoute.of(context);
      if (route != null && route.impliesAppBarDismissal) {
        // 在顶栏内部构建，让自定义按钮能读取局部配色和样式变量。
        leading = Builder(
          builder: (context) => (backButtonBuilder ?? _backButton)(
            context,
            close: route is PageRoute && route.fullscreenDialog,
            onTap: (event) {
              if (!event.defaultPrevented) Navigator.maybePop(context);
            },
          ),
        );
      }
    }
    return NavigationToolbar(
      leading: leading,
      middle: title == null
          ? null
          : flutter.DefaultTextStyle.merge(
              maxLines: 1,
              softWrap: false,
              overflow: .ellipsis,
              child: Div(
                semantics: Semantics(header: true),
                style: const Style(maxLines: 1, softWrap: false, textOverflow: .ellipsis),
                child: title,
              ),
            ),
      trailing: actions.isEmpty ? null : Row(mainAxisSize: .min, children: actions),
      centerMiddle: centerTitle,
      middleSpacing: middleSpacing,
    );
  }

  /// 未定制返回按钮时只提供图标和点击区域，不依赖上层组件库。
  static Widget _backButton(BuildContext context, {required bool close, required EventHandler<TapEventDetails> onTap}) {
    return Button(
      style: const Style(width: 48, height: '100%', cursor: SystemMouseCursors.click),
      onTap: onTap,
      child: close
          ? '×'
          : Directionality.of(context) == .rtl
          ? '→'
          : '←',
    );
  }

  @override
  State<AppBar> createState() => _AppBarState();
}

class _AppBarState extends State<AppBar> {
  ScrollNotificationObserverState? _observer;
  bool _scrolledUnder = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observe();
  }

  @override
  void didUpdateWidget(AppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.scrolledUnderStyle == null) != (oldWidget.scrolledUnderStyle == null)) _observe();
  }

  /// 跟随最近的页面观察器，关闭滚动样式时同步还原。
  void _observe() {
    final next = widget.scrolledUnderStyle == null ? null : ScrollNotificationObserver.maybeOf(context);
    if (next == _observer) return;
    _observer?.removeListener(_onScroll);
    _observer = next;
    _scrolledUnder = false;
    next?.addListener(_onScroll);
  }

  /// 反向列表的视觉顶部是最大偏移；内层页面的列表也可能是 depth 0。
  void _onScroll(ScrollNotification event) {
    if (event is! ScrollUpdateNotification || event.depth != 0) return;
    final under = switch (event.metrics.axisDirection) {
      .down => event.metrics.extentBefore > 0,
      .up => event.metrics.extentAfter > 0,
      _ => _scrolledUnder,
    };
    if (under == _scrolledUnder ||
        event.context?.findAncestorStateOfType<ScrollNotificationObserverState>() != _observer) {
      return;
    }
    setState(() => _scrolledUnder = under);
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = widget.ignoreStatusBar ? 0.0 : MediaQuery.paddingOf(context).top;
    final style = (widget.style ?? const Style())
        .merge(_scrolledUnder ? widget.scrolledUnderStyle : null)
        ._withInset(context, top);
    // 原生 Text、Icon 与 Div 使用同一份样式，滚动时保持工具栏子树不变。
    final iconColor = style.iconColor ?? style.color;
    final bar = Card(
      style: style.copyWith(iconColor: iconColor),
      child: SafeArea(
        top: !widget.ignoreStatusBar,
        bottom: false,
        child: flutter.DefaultTextStyle.merge(
          style: Style.toTextStyle(style),
          child: flutter.IconTheme.merge(
            data: flutter.IconThemeData(color: iconColor, size: style.iconSize),
            child: widget.child,
          ),
        ),
      ),
    );
    if (widget.ignoreStatusBar) return bar;

    // 只在管理系统栏时订阅页面底色。状态栏按页面、工具栏、渐变首色和遮罩的绘制顺序合成。
    var background = ThemeModeProvider.isDark(context) ? const Color(0xff000000) : const Color(0xffffffff);
    final page = Scaffold.maybeOf(context)?.state.widget.style?.resolveEnvironment(context);
    if (page?.bgColor case final color?) background = Color.alphaBlend(color, background);
    if (style.bgColor case final color?) background = Color.alphaBlend(color, background);
    if (style.gradient case final gradient?) background = Color.alphaBlend(gradient.colors.first, background);
    final scrim = top > 0 ? widget.statusBarScrim : null;
    // 比较白色与黑色图标的对比度 1.05 / (L + .05) 和 (L + .05) / .05。
    final adjusted = (scrim == null ? background : Color.alphaBlend(scrim, background)).computeLuminance() + .05;
    final dark = adjusted * adjusted < 1.05 * .05;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: dark ? .light : .dark,
        statusBarBrightness: dark ? .dark : .light,
      ),
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: .none,
        children: [
          bar,
          if (scrim != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: top,
              child: Div(
                style: Style(bgColor: scrim, pointerEvents: .none),
              ),
            ),
        ],
      ),
    );
  }
}
