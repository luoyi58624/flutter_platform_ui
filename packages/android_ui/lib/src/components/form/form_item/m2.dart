part of 'index.dart';

extension on AndroidFormItem {
  Style _m2Label(BuildContext context, bool dense, FormLabelPosition position) => .new(
    direction: Directionality.of(context),
    alignment: position == .top ? AlignmentDirectional.centerStart : null,
    fontSize: dense ? 12 : 14,
    lineHeight: 1.5,
    padding: position == .top ? EdgeInsets.only(bottom: dense ? 4 : 8) : EdgeInsetsDirectional.only(end: 12),
  );
}
