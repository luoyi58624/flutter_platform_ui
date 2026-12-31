part of 'index.dart';

extension on AndroidPopupMenu {
  Widget _m3Card(BuildContext context, Widget child) => IntrinsicWidth(
    child: AndroidCard(
      style: .new(
        bgColor: Div.of(context).surfaceContainer,
        boxShadow: AndroidShadow.button,
        borderRadius: .circular(4),
        padding: .symmetric(vertical: 8),
      ),
      child: child,
    ),
  );
}
