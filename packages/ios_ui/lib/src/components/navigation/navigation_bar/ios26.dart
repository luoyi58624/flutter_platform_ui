part of 'index.dart';

extension on CupertinoNavigationBar {
  /// 默认让内容透到标题周围。滚动到栏下、使用自定义底色或高对比度时才铺底。
  _BarSkin _ios26(Style under, {required bool contrast, required bool tinted}) =>
      (inset: 8, edge: null, resting: contrast || tinted ? under : null, scrolled: contrast ? null : under);
}
