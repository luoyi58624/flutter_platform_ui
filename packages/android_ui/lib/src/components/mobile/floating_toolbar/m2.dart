part of 'index.dart';

extension on AndroidFloatingToolbarState {
  Style _m2Surface(StyleContext vars) {
    final ink = vars.isDark ? const Color(0xffe8eaed) : const Color(0xff222222);
    return .new(
      bgColor: .new(0xeafdfdfd),
      onDark: .new(bgColor: .new(0xe82c2c2c)),
      borderRadius: .circular(10),
      clipBehavior: .antiAlias,
      backdropFilter: Filter(blur: 13),
      boxShadow: AndroidShadow.menu,
      fontSize: 14,
      fontWeight: .w600,
      color: ink,
      iconColor: ink,
    );
  }
}
