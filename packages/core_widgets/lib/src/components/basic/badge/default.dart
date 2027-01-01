part of 'badge.dart';

const _defaultColor = Color(0xff2861dd);
const _height = 18.0;
const _dotSize = 8.0;

extension _BadgeStyle on BadgeState {
  Style get _markStyle => widget.isDot
      ? .new(width: _dotSize, height: _dotSize, bgColor: bgColor, borderRadius: .circular(_dotSize / 2))
      : .new(
          height: _height,
          minWidth: _height,
          padding: .symmetric(horizontal: 6),
          alignment: .center,
          bgColor: bgColor,
          color: const .new(0xffffffff),
          fontSize: 12,
          lineHeight: 1,
          softWrap: false,
          borderRadius: .circular(_height / 2),
        );
}
