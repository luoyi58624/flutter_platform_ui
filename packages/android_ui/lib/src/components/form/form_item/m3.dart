part of 'index.dart';

extension on AndroidFormItem {
  /// M3 紧凑标签与输入框辅助文字共用 12/16 字型。
  Style _m3Label(BuildContext context, bool dense, FormLabelPosition position) => .new(
    direction: Directionality.of(context),
    alignment: position == .top ? AlignmentDirectional.centerStart : null,
    color: Div.of(context).iconColor,
    fontSize: dense ? 12 : 14,
    lineHeight: dense ? 16 / 12 : 20 / 14,
    letterSpacing: dense ? .4 : .1,
    fontWeight: .w500,
    padding: position == .top
        ? EdgeInsetsDirectional.only(start: 16, bottom: dense ? 4 : 8)
        : EdgeInsetsDirectional.only(end: 12),
  );
}
