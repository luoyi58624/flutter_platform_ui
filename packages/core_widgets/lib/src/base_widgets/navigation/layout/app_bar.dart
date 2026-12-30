part of 'index.dart';

/// [Tokens.appBar]：顶栏通用外观，阴影层级由具体品牌绘制。
@immutable
class const AppBarThemeData({
  /// 外观及不含安全区的高度。
  final Style? style,

  /// 标题居中。
  final bool? centerTitle,

  /// 是否在状态栏叠加遮罩。
  final bool? statusBarShadow,

  /// 默认阴影层级。
  final double? elevation,

  /// 正文滚入顶栏下方时的阴影层级。
  final double? scrolledUnderElevation,
}) implements ElMergeModel<AppBarThemeData> {
  this
    : assert(elevation == null || elevation >= 0 && elevation < double.infinity),
      assert(scrolledUnderElevation == null || scrolledUnderElevation >= 0 && scrolledUnderElevation < double.infinity);

  @override
  AppBarThemeData merge(AppBarThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          centerTitle: other.centerTitle ?? centerTitle,
          statusBarShadow: other.statusBarShadow ?? statusBarShadow,
          elevation: other.elevation ?? elevation,
          scrolledUnderElevation: other.scrolledUnderElevation ?? scrolledUnderElevation,
        );
}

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

  /// 背景延伸到状态栏。默认白底，传空样式可透明。数值高度不含顶部安全区，未指定高度时由内容决定。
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
          : Div(
              semantics: const .new(header: true),
              style: const .new(maxLines: 1, softWrap: false, textOverflow: .ellipsis),
              child: title,
            ),
      trailing: actions.isEmpty ? null : Row(mainAxisSize: .min, children: actions),
      centerMiddle: centerTitle,
      middleSpacing: middleSpacing,
    );
  }

  /// 未定制返回按钮时只提供图标和点击区域，不依赖上层组件库。
  static Widget _backButton(BuildContext context, {required bool close, required EventHandler<TapEventDetails> onTap}) {
    return Button(
      inheritTheme: false,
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
  ValueListenable<bool>? _observer;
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
    final next = widget.scrolledUnderStyle == null ? null : Scaffold.maybeOf(context)?.state.scrolledUnder;
    if (next == _observer) return;
    _observer?.removeListener(_onScroll);
    _observer = next;
    _scrolledUnder = next?.value ?? false;
    next?.addListener(_onScroll);
  }

  void _onScroll() {
    setState(() => _scrolledUnder = _observer!.value);
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = widget.ignoreStatusBar ? 0.0 : MediaQuery.paddingOf(context).top;
    final under = _scrolledUnder ? widget.scrolledUnderStyle : null;
    // 滚动变体只叠在调用方配置的顶栏上，不把默认外观混入自定义样式。
    final Style surface =
        widget.style?.merge(under) ??
        under ??
        StyleContext(context).getVar<AppBarThemeData>(Tokens.appBar)?.style ??
        const .new(bgColor: .new(0xffffffff), color: .new(0xff1b2738), fontWeight: .w600);
    final style = surface._withInset(context, top);
    // 文字和图标直接继承顶栏样式，滚动时保持工具栏子树不变。
    final iconColor = style.iconColor ?? style.color;
    final bar = Card(
      inheritTheme: false,
      style: style.copyWith(iconColor: iconColor),
      child: SafeArea(top: !widget.ignoreStatusBar, bottom: false, child: widget.child),
    );
    if (widget.ignoreStatusBar) return bar;

    // 只在管理系统栏时订阅页面底色。状态栏按页面、工具栏、渐变首色和遮罩的绘制顺序合成。
    var background = ThemeModeProvider.isDark(context) ? const Color(0xff000000) : const Color(0xffffffff);
    final page = Scaffold.maybeOf(context)?.style.resolveEnvironment(context);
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
              child: IgnorePointer(
                child: Div(style: .new(bgColor: scrim)),
              ),
            ),
        ],
      ),
    );
  }
}
