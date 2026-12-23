import 'label.dart' show ElLabelModel;

/// 带禁用标记的标签与值选项。
class ElOption extends ElLabelModel {
  /// 创建选项；未指定 [disabled] 时允许激活。
  const ElOption({super.label, super.value, this.disabled});

  /// 是否禁止用户激活此选项，仅 `true` 表示禁用。
  final bool? disabled;

  @override
  List<Object?> get props => [...super.props, disabled];
}
