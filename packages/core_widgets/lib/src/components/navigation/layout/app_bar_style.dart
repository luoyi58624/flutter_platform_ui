part of 'index.dart';

const Style _defaultAppBarStyle = .new(bgColor: .new(0xffffffff), color: .new(0xff1b2738), fontWeight: .w600);
const Style _appBarTitleStyle = .new(maxLines: 1, softWrap: false, textOverflow: .ellipsis);
const Style _appBarBackStyle = .new(alignment: .center, width: 48, height: '100%', cursor: SystemMouseCursors.click);

extension _AppBarColors on Style {
  /// 只在管理系统栏时订阅页面底色，按页面、顶栏、渐变首色和遮罩的绘制顺序计算图标对比度。
  SystemUiOverlayStyle _statusBarStyle(BuildContext context, Color? scrim) {
    Color background = ThemeModeProvider.isDark(context) ? const .new(0xff000000) : const .new(0xffffffff);
    final page = Scaffold.maybeOf(context)?.style.resolveEnvironment(context);
    if (page?.bgColor case final color?) background = Color.alphaBlend(color, background);
    if (bgColor case final color?) background = Color.alphaBlend(color, background);
    if (gradient case final fill?) background = Color.alphaBlend(fill.colors.first, background);
    // 比较白色与黑色图标的对比度 1.05 / (L + .05) 和 (L + .05) / .05。
    final adjusted = (scrim == null ? background : Color.alphaBlend(scrim, background)).computeLuminance() + .05;
    final dark = adjusted * adjusted < 1.05 * .05;
    return .new(
      statusBarColor: const .new(0x00000000),
      statusBarIconBrightness: dark ? .light : .dark,
      statusBarBrightness: dark ? .dark : .light,
    );
  }
}
