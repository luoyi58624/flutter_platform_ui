part of 'index.dart';

/// [Tokens.appBar]：顶栏的通用外观和标题位置。
@immutable
class const AppBarThemeData({
  /// 外观及不含安全区的高度。
  final Style? style,

  /// 标题居中。
  final bool? centerTitle,
}) implements ElMergeModel<AppBarThemeData> {
  @override
  AppBarThemeData merge(AppBarThemeData? other) => other == null
      ? this
      : .new(style: style?.merge(other.style) ?? other.style, centerTitle: other.centerTitle ?? centerTitle);
}

/// 构建顶栏返回按钮。全屏对话框的 [close] 为 true，应显示关闭图标。
/// 直接把 [onTap] 传给按钮即可，路由退出由 [AppBar] 处理。
typedef BackButtonBuilder = Widget Function(
  BuildContext context, {
  required bool close,
  required EventHandler<TapEventDetails> onTap,
});

/// 顶栏负责状态栏、安全区和页面滚动。自定义内容传 [child]，单行标题用 [AppBar.buildToolbar]。
class AppBar extends StatefulWidget {
  /// 自定义顶栏，不隐式创建返回按钮。
  const AppBar({
    super.key,
    this.style,
    this.scrolledUnderStyle,
    this.statusBarScrim,
    this.ignoreStatusBar = false,
    required Widget this.child,
  }) : _toolbar = null;

  /// 使用现有工具栏槽位直接构造顶栏。显式 leading 优先，否则在可退出的路由上自动提供返回按钮。
  /// title 可以是文字或组件，actions 按阅读方向排列，标题承担标题语义。
  const AppBar.buildToolbar({
    super.key,
    this.style,
    this.scrolledUnderStyle,
    this.statusBarScrim,
    this.ignoreStatusBar = false,
    Widget? leading,
    bool automaticallyImplyLeading = true,
    BackButtonBuilder? backButtonBuilder,
    Object? title,
    List<Widget> actions = const [],
    bool? centerTitle,
  }) : child = null,
       _toolbar = (
         leading: leading,
         automatic: automaticallyImplyLeading,
         back: backButtonBuilder,
         title: title,
         actions: actions,
         center: centerTitle,
       );

  /// 顶栏外观。数值高度不包含顶部安全区，未指定高度时由内容决定。
  final Style? style;

  /// 本页纵向正文滚离顶部时叠加的样式。
  final Style? scrolledUnderStyle;

  /// 只覆盖顶部状态栏的颜色，不改变工具栏背景。
  final Color? statusBarScrim;

  /// 不预留顶部空间，也不更改系统状态栏外观。
  final bool ignoreStatusBar;

  /// 自定义内容；使用工具栏时为 null。
  final Widget? child;
  final ({Widget? leading, bool automatic, BackButtonBuilder? back, Object? title, List<Widget> actions, bool? center})?
  _toolbar;

  @override
  // ignore: no_logic_in_create_state
  AppBarState createState() => Components.instance.createAppBarState();
}

/// 只监听最近页面的正文。平台无需再套一层顶栏来处理路由和安全区。
class AppBarState extends State<AppBar> {
  /// 合并祖先与局部预设，保留具体平台的主题类型。
  @protected
  AppBarThemeData get themeData => StyleContext(context).getVar<AppBarThemeData>(Tokens.appBar) ?? const .new();

  @override
  Widget build(BuildContext context) {
    if (widget.child case final child?) return _surface(child, widget.style ?? _defaultAppBarStyle);
    var local = widget.style;
    final config = local?.vars?[Tokens.appBar] as AppBarThemeData?;
    if (config != null) local = local!.copyWith(vars: {...?local.vars}..remove(Tokens.appBar));
    final theme = themeData.merge(config);
    final style = theme.style?.merge(local) ?? local;
    return buildToolbar(theme, style);
  }

  /// 平台在这里计算表面色、滚动反馈和工具栏布局。
  @protected
  Widget buildToolbar(AppBarThemeData theme, Style? style) => buildBar(
    style: const Style(height: 56).merge(style ?? _defaultAppBarStyle),
    centerTitle: theme.centerTitle ?? false,
  );

  /// 统一标题、路由返回和按钮语义。工具栏不会因为正文滚动被重新创建。
  @protected
  Widget buildBar({
    required Style style,
    required bool centerTitle,
    Style? scrolledUnderStyle,
    Color? statusBarScrim,
    Object? fallbackTitle,
    BackButtonBuilder? backButtonBuilder,
    Widget Function(Widget child)? leadingSlot,
    Widget Function(Widget child)? actionSlot,
    Style? toolbarStyle,
    double middleSpacing = NavigationToolbar.kMiddleSpacing,
  }) {
    final bar = widget._toolbar!;
    var leading = bar.leading;
    if (leading == null && bar.automatic) {
      final route = ModalRoute.of(context);
      if (route != null && route.impliesAppBarDismissal) {
        // 返回按钮须在栏内构建，才能读取局部图标与前景色。
        leading = Builder(
          builder: (context) => (bar.back ?? backButtonBuilder ?? _backButton)(
            context,
            close: route is PageRoute && route.fullscreenDialog,
            onTap: (event) {
              if (!event.defaultPrevented) Navigator.maybePop(context);
            },
          ),
        );
      }
    }
    final title = bar.title ?? fallbackTitle;
    final toolbar = NavigationToolbar(
      leading: leading == null ? null : leadingSlot?.call(leading) ?? leading,
      middle: title == null ? null : Div(semantics: const .new(header: true), style: _appBarTitleStyle, child: title),
      trailing: bar.actions.isEmpty
          ? null
          : Row(mainAxisSize: .min, children: actionSlot == null ? bar.actions : bar.actions.map(actionSlot).toList()),
      centerMiddle: bar.center ?? centerTitle,
      middleSpacing: middleSpacing,
    );
    return _surface(
      toolbarStyle == null ? toolbar : Div(style: toolbarStyle, child: toolbar),
      style,
      under: scrolledUnderStyle,
      scrim: statusBarScrim,
    );
  }

  /// 未定制返回按钮时只提供图标和点击区域，不依赖上层组件库。
  static Widget _backButton(BuildContext context, {required bool close, required EventHandler<TapEventDetails> onTap}) {
    return Div(
      event: Button.wrapEvent(onTap: onTap),
      semantics: Button.wrapSemantics(onTap: onTap),
      style: _appBarBackStyle,
      child: close
          ? '×'
          : Directionality.of(context) == .rtl
          ? '→'
          : '←',
    );
  }

  Widget _surface(Widget child, Style style, {Style? under, Color? scrim}) {
    final scrolled = widget.scrolledUnderStyle ?? under;
    final observer = scrolled == null ? null : Scaffold.maybeOf(context)?.state.scrolledUnder;
    final mask = widget.statusBarScrim ?? scrim;
    if (observer == null) return _decorate(context, child, style, mask);
    return ValueListenableBuilder(
      valueListenable: observer,
      child: child,
      builder: (context, active, child) => _decorate(context, child!, active ? style.merge(scrolled) : style, mask),
    );
  }

  Widget _decorate(BuildContext context, Widget child, Style surface, Color? mask) {
    final top = widget.ignoreStatusBar ? 0.0 : MediaQuery.paddingOf(context).top;
    final style = surface._withInset(context, top);
    // 文字和图标直接继承顶栏样式，滚动时保持工具栏子树不变。
    final iconColor = style.iconColor ?? style.color;
    final bar = Div(
      semantics: const .new(container: true, explicitChildNodes: true),
      style: style.copyWith(iconColor: iconColor),
      child: SafeArea(top: !widget.ignoreStatusBar, bottom: false, child: child),
    );
    if (widget.ignoreStatusBar) return bar;

    final scrim = top > 0 ? mask : null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: style._statusBarStyle(context, scrim),
      child: Stack(
        fit: .passthrough,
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
