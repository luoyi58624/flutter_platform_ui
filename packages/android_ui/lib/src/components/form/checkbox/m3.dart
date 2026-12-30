part of 'index.dart';

extension<T> on AndroidCheckbox<T> {
  /// 勾和半选横线使用填色的对应前景色，不让透明图标露出后面的卡面。
  Object _m3Check(BuildContext context, bool? checked, bool inactive) {
    if (checked == null && indeterminateIcon != null) return indeterminateIcon!;
    final vars = Div.of(context);
    final ink = inactive
        ? vars.textColor.withValues(alpha: .38)
        : checked == false
        ? vars.iconColor
        : vars.primary;
    return Div(
      style: .new(
        width: size,
        height: size,
        alignment: .center,
        borderRadius: .circular(2),
        border: checked == false ? .all(borderColor: ink, borderWidth: 2, align: .inside) : null,
        bgColor: checked == false ? null : ink,
        iconColor: inactive ? vars.bgColor : vars.onFill(ink),
        iconSize: size,
      ),
      child: checked == false
          ? null
          : checked == null
          ? Icons.remove
          : Icons.check,
    );
  }
}
