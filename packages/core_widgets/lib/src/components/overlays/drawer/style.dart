part of 'drawer.dart';

const Color _defaultModalColor = .new(0x99000000);
const Color _transparent = .new(0x00000000);
const Style _defaultDrawerStyle = .new(bgColor: .new(0xffffffff), color: .new(0xff1b2738));

extension _DrawerColors on _DrawerPanel {
  /// 根据抽屉下方的实际颜色，选择对比度更高的系统图标。
  SystemUiOverlayStyle _statusBarStyle(BuildContext context, Style resolved) {
    final adjusted = _surface(context, resolved).computeLuminance() + .05;
    final dark = adjusted * adjusted < 1.05 * .05;
    return .new(
      statusBarColor: _transparent,
      statusBarIconBrightness: dark ? .light : .dark,
      statusBarBrightness: dark ? .dark : .light,
    );
  }

  /// 局部表面变量已合成，不能重复叠加遮罩。未声明时按页面、遮罩、面板的绘制顺序估算。
  Color _surface(BuildContext context, Style resolved) {
    if (resolved.vars?[Tokens.currentBgColor] case final Color color) return color;
    final Color page =
        Div.maybeOf(context)?.currentBgColor ??
        (ThemeModeProvider.isDark(context) ? const .new(0xff000000) : const .new(0xffffffff));
    var color = Color.alphaBlend(modalColor, page);
    if (resolved.bgColor case final fill?) color = Color.alphaBlend(fill, color);
    if (resolved.gradient case final gradient?) color = Color.alphaBlend(gradient.colors.first, color);
    return color;
  }
}
