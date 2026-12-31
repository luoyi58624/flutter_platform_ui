part of 'checkbox.dart';

const _unchecked = Style(
  width: 18,
  height: 18,
  alignment: .center,
  borderRadius: .all(.circular(4)),
  border: .all(borderWidth: 1.5, borderColor: .new(0xff78869b)),
  iconSize: 14,
  iconColor: .new(0xffffffff),
);

/// 全选和半选共用底色，标记由控件按三态选择。
const _checked = Style(
  width: 18,
  height: 18,
  alignment: .center,
  borderRadius: .all(.circular(4)),
  bgColor: .new(0xff2861dd),
  iconSize: 14,
  iconColor: .new(0xffffffff),
);
