part of 'index.dart';

extension on AndroidPopupMenu {
  /// 外壳跟随整体缩放，内容淡入由基础 PopupMenu 单独处理。
  Widget _card(BuildContext context, Widget child) => IntrinsicWidth(
    child: AndroidCard(
      style: .new(
        bgColor: AndroidMenuInk.elevatedSurface(Div.of(context)),
        boxShadow: AndroidShadow.menu,
        borderRadius: .circular(4),
        padding: const .symmetric(vertical: 8),
      ),
      child: child,
    ),
  );
}
