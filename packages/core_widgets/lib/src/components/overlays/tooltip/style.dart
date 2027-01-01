part of 'tooltip.dart';

const Style _desktopStyle = .new(
  padding: .all(5),
  borderRadius: .all(.circular(4)),
  bgColor: .new(0xe6222222),
  color: .new(0xffffffff),
);

extension _TooltipStyle on TooltipState {
  /// 移动端为长按提示留出阅读空间，并根据当前明暗模式反转底色与前景色。
  Style _mobileStyle(BuildContext context) {
    final dark = ThemeModeProvider.isDark(context);
    final Color ink = dark ? const .new(0xff000000) : const .new(0xffffffff);
    return .new(
      maxWidth: 280,
      minHeight: 34,
      widthFactor: 1,
      heightFactor: 1,
      alignment: .center,
      padding: const .symmetric(horizontal: 12, vertical: 7),
      borderRadius: .circular(8),
      bgColor: dark ? const .new(0xe6ffffff) : const .new(0xe6616161),
      color: ink,
      iconColor: ink,
      fontSize: 14,
      lineHeight: 20 / 14,
    );
  }
}
