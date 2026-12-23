/// 规则校验对象（同步校验）。
class ElFormRule {
  const ElFormRule({required this.validator, required this.message});

  /// 验证函数，返回 false 表示未通过验证
  final bool Function(ElFormRule rule, dynamic value) validator;

  /// 错误文本提示
  final String message;
}

/// 必填规则：null / 空白字符串 / 空集合视为未填
class ElRequiredFormRule extends ElFormRule {
  static bool validate(ElFormRule rule, dynamic v) {
    if (v == null) return false;
    if (v is String && v.trim().isEmpty) return false;
    if (v is Iterable && v.isEmpty) return false;
    if (v is Map && v.isEmpty) return false;
    return true;
  }

  const ElRequiredFormRule({super.validator = validate, required super.message});
}

/// 范围区间规则：字符串 / 集合比长度，数字比大小
class ElRangeFormRule extends ElFormRule {
  static bool validate(ElFormRule rule, dynamic v) {
    final range = rule as ElRangeFormRule;
    final num? measured = switch (v) {
      num value => value,
      String text => text.length,
      Iterable items => items.length,
      Map entries => entries.length,
      _ => null,
    };
    return measured != null && measured >= range.min && (range.max == null || measured <= range.max!);
  }

  const ElRangeFormRule({super.validator = validate, required super.message, this.min = 0, this.max});

  final int min;
  final int? max;
}
