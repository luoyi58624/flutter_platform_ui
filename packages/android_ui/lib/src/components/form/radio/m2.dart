part of 'index.dart';

extension<T> on AndroidRadio<T> {
  /// 标记跟随基础控件的状态；文字点击时波纹中心仍锚定这里。
  Widget _content(BuildContext context, GlobalKey marker) {
    final checked = Div.of(context).isSelected;
    return ChoiceContent.build(
      context,
      marker: marker,
      diameter: 40 + (size - 20).clamp(0.0, double.infinity),
      glyph: checked ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      iconSize: size * 24 / 20,
      checked: checked,
      disabled: disabled,
      label: label,
      labelStyle: labelStyle,
    );
  }
}
