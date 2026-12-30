part of 'input.dart';

/// 单行、多行和数字输入框共用的默认外观。
const _defaultStyle = Style(
  minHeight: 40,
  padding: .symmetric(horizontal: 10, vertical: 8),
  color: .new(0xff24324a),
  bgColor: .new(0xffffffff),
  border: .all(borderColor: .new(0xffc2cddd)),
  borderRadius: .all(.circular(6)),
  onFocus: .new(border: .all(borderColor: .new(0xff2861dd))),
  onDisabled: .new(bgColor: .new(0xfff4f7fc), opacity: .6),
);

const _defaultPlaceholderStyle = Style(color: .new(0xff687991));
