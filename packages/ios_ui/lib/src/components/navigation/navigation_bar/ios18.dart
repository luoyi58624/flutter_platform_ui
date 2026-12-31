part of 'index.dart';

extension on CupertinoNavigationBar {
  /// 经典导航栏一直显示材质和底部发丝线。
  _BarSkin _ios18(Color ink, Style under) => (
    inset: 4,
    edge: .only(borderBottom: .new(borderColor: ink.withValues(alpha: .23), borderWidth: .5)),
    resting: under,
    scrolled: null,
  );
}
