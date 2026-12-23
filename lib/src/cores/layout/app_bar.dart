part of 'index.dart';

/// 处理顶部安全区和系统状态栏明暗，不规定导航内容的布局。
///
/// 子类或调用方可将 [NavigationToolbar]、[Row] 等直接传给 [child]：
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

  /// 是否忽略系统状态栏。为 true 时仅保留工具栏自身高度，不管理状态栏外观。
  final bool ignoreStatusBar = false,

  /// 位于状态栏下方的内容。
  required final Widget child,
}) extends StatelessWidget {
  /// 在祖先的 [Style.vars] 中设置顶栏样式，实例的 [style] 优先。
  static const $style = '--el-app-bar-style';

  @override
  Widget build(BuildContext context) {
    final theme = StyleContextAccess.read(context);
    final base = theme.getVar<Style>($style)?.merge(style) ?? style;
    final top = ignoreStatusBar ? 0.0 : MediaQuery.paddingOf(context).top;
    final surface = base?._withInset(context, top);
    final bar = Card(
      style: surface,
      child: SafeArea(top: !ignoreStatusBar, bottom: false, child: child),
    );
    if (ignoreStatusBar) return bar;

    // 仅声明本区域的状态栏外观，路由切换时由 Flutter 自动恢复。
    var background = theme.currentBgColor;
    if (surface?.bgColor case final color?) background = Color.alphaBlend(color, background);
    if (surface?.gradient case final gradient?) background = Color.alphaBlend(gradient.colors.first, background);
    final dark = background.isDark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: dark ? .light : .dark,
        statusBarBrightness: dark ? .dark : .light,
      ),
      child: bar,
    );
  }
}
