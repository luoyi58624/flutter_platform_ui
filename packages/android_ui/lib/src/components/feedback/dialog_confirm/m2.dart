part of 'index.dart';

extension on AndroidDialogConfirm {
  /// 36 高按钮上下各 8，其中各 6 给热区，剩余各 2 才是外边距。
  double _m2ActionInset(double height) => 8 - (48 - height).clamp(0.0, 12.0) / 2;
}
