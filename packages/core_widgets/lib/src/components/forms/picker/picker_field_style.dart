part of 'picker_field.dart';

/// 日期和时间字段共用的默认触发器外观。
const _defaultTriggerStyle = Style(
  minWidth: 120,
  minHeight: 40,
  padding: .symmetric(horizontal: 10, vertical: 8),
  alignment: AlignmentDirectional.centerStart,
  widthFactor: 1,
  heightFactor: 1,
  bgColor: .new(0xffffffff),
  color: .new(0xff24324a),
  border: .all(borderColor: .new(0xffc2cddd)),
  borderRadius: .all(.circular(6)),
  onFocus: .new(border: .all(borderColor: .new(0xff2861dd))),
  onDisabled: .new(bgColor: .new(0xfff4f7fc), opacity: .6),
);
