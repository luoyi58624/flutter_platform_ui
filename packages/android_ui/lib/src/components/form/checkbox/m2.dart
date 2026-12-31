part of 'index.dart';

extension<T> on AndroidCheckboxState<T> {
  Object _m2Check(bool? checked) => switch (checked) {
    null => widget.indeterminateIcon ?? Icons.indeterminate_check_box,
    true => Icons.check_box,
    false => Icons.check_box_outline_blank,
  };
}
