part of 'card.dart';

const _defaultStyle = Style(
  padding: .all(12),
  bgColor: .new(0xffffffff),
  color: .new(0xff344563),
  border: .all(borderColor: .new(0xffc2cddd)),
  borderRadius: .all(.circular(8)),
  onSelected: .new(
    bgColor: .new(0xfff4f7fc),
    border: .all(borderColor: .new(0xff2861dd)),
  ),
  onDisabled: .new(opacity: .45),
);
