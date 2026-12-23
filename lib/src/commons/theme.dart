import 'package:el_annotation/el_annotation.dart';

/// 组件外观变体，留空时由品牌预设选择。
enum ElComponentVariant {
  /// 平台基础外观。
  base,

  /// 实心填充。
  flat,

  /// 描边。
  outline,

  /// 文本。
  text,
}

enum ElThemeType implements ElSerialize<ElThemeType> {
  primary,
  success,
  info,
  warning,
  error,

  /// 辅助强调色，独立于主色，不表示业务状态。
  secondary;

  static const List<ElThemeType> statusTypes = [success, info, warning, error];

  static const List<ElThemeType> types = [primary, secondary, ...statusTypes];

  @override
  ElThemeType? deserialize(String? str) =>
      str == null ? null : values.asNameMap()[str];

  @override
  String? serialize(ElThemeType? obj) => obj?.name;
}

enum ElLevelType implements ElSerialize<ElLevelType> {
  xs,
  sm,
  md,
  lg,
  xl;

  static const List<ElLevelType> types = [xs, sm, md, lg, xl];

  @override
  ElLevelType? deserialize(String? str) =>
      str == null ? null : values.asNameMap()[str];

  @override
  String? serialize(ElLevelType? obj) => obj?.name;
}
