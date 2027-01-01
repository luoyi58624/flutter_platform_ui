part of 'form.dart';

/// 默认预留一行错误提示的空间。
const _defaultItemStyle = Style(margin: .only(bottom: 20));
const _defaultErrorStyle = Style(color: .new(0xffb42318), fontSize: 12, padding: .only(top: 2));
const _sideLabelStyle = Style(fontSize: 14, fontWeight: .w500, padding: EdgeInsetsDirectional.only(end: 10));
const _topLabelStyle = Style(fontSize: 14, fontWeight: .w500, padding: .only(bottom: 6));

/// 基础表单项的错误提示默认浮在字段下方；三个部位允许单独替换。
class DefaultFormItemState extends FormItemState {
  @override
  Widget build(BuildContext context) => buildFormItem(context, growForError: false);

  @override
  FormItemThemeData buildDefaultStyle(FormLabelPosition position) {
    final base = super.buildDefaultStyle(position);
    return .new(
      style: widget.style ?? base.style ?? _defaultItemStyle,
      labelStyle: widget._local?.labelStyle ?? base.labelStyle ?? (position == .top ? _topLabelStyle : _sideLabelStyle),
      errorStyle: widget._local?.errorStyle ?? base.errorStyle ?? _defaultErrorStyle,
    );
  }
}
