import 'package:el_annotation/el_annotation.dart';

/// 组件外观变体，留空时由品牌预设选择。
enum ComponentVariant {
  /// 平台基础外观。
  base,

  /// 实心填充。
  flat,

  /// 描边。
  outline,

  /// 文本。
  text,
}

enum ThemeType implements ElSerialize<ThemeType> {
  primary,
  success,
  info,
  warning,
  error,

  /// 辅助强调色，独立于主色，不表示业务状态。
  secondary;

  static const List<ThemeType> statusTypes = [success, info, warning, error];

  static const List<ThemeType> types = [primary, secondary, ...statusTypes];

  @override
  ThemeType? deserialize(String? str) => str == null ? null : values.asNameMap()[str];

  @override
  String? serialize(ThemeType? obj) => obj?.name;
}

enum LevelType implements ElSerialize<LevelType> {
  xs,
  sm,
  md,
  lg,
  xl;

  static const List<LevelType> types = [xs, sm, md, lg, xl];

  @override
  LevelType? deserialize(String? str) => str == null ? null : values.asNameMap()[str];

  @override
  String? serialize(LevelType? obj) => obj?.name;
}
