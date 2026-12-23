import 'package:equatable/equatable.dart' show Equatable;

/// 标签与值的基础模型；标签可为文字或由上层界面展示的对象。
class const ElLabelModel({final Object? label, final Object? value}) with Equatable {
  @override
  bool? get stringify => true;

  @override
  List<Object?> get props => [label, value];
}
