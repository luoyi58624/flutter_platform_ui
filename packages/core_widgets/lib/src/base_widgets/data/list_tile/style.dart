part of 'index.dart';

const _defaultSpacing = 8.0;

const _defaultStyle = Style(
  minHeight: 40,
  padding: .symmetric(horizontal: 12, vertical: 8),
  borderRadius: .all(.circular(6)),
  onSelected: .new(bgColor: .new(0xffe8efff), color: .new(0xff2861dd)),
  onDisabled: .new(opacity: .45),
);

/// 只有可点击的行才提供指针和键盘反馈。
final _interactiveStyle = _defaultStyle.copyWith(
  cursor: SystemMouseCursors.click,
  onHover: const Style(bgColor: .new(0xfff4f7fc)),
  onTap: const Style(bgColor: .new(0xffdae6ff)),
  onFocusVisible: const Style(outline: .new(outlineWidth: 2, outlineOffset: -2, outlineColor: .new(0xff2861dd))),
  onDisabled: const Style(opacity: .45, cursor: SystemMouseCursors.forbidden),
);
