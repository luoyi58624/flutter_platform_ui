part of 'index.dart';

extension<T> on AndroidCheckbox<T> {
  /// 半选可替换图标；无论点哪里，波纹都以标记为中心。
  Widget _content(BuildContext context, GlobalKey marker, bool? checked, bool inactive) {
    final glyph = switch (checked) {
      null => indeterminateIcon ?? Icons.indeterminate_check_box,
      true => Icons.check_box,
      false => Icons.check_box_outline_blank,
    };
    return ChoiceContent.build(
      context,
      marker: marker,
      diameter: 40 + (size - 18).clamp(0.0, double.infinity),
      glyph: markerBuilder?.call(context, checked) ?? glyph,
      iconSize: checked == null && indeterminateIcon != null ? size : size * 24 / 18,
      checked: checked != false,
      disabled: inactive,
      label: label,
      labelStyle: labelStyle,
    );
  }
}
