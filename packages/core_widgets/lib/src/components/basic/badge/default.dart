part of 'badge.dart';

const _defaultColor = Color(0xff2861dd);
const _height = 18.0;
const _dotSize = 8.0;

const _dot = Style(width: _dotSize, height: _dotSize, borderRadius: .all(.circular(_dotSize / 2)));
const _count = Style(
  height: _height,
  minWidth: _height,
  padding: .symmetric(horizontal: 6),
  alignment: .center,
  color: .new(0xffffffff),
  fontSize: 12,
  lineHeight: 1,
  softWrap: false,
  borderRadius: .all(.circular(_height / 2)),
);
