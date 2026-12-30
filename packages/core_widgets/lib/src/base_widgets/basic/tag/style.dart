part of 'tag.dart';

// 仅在没有自定义外观时使用。静态标签不显示可点击的指针和悬停反馈。
const _plain = Style(
  padding: .symmetric(horizontal: 12, vertical: 6),
  borderRadius: .all(.circular(16)),
  bgColor: .new(0xfff4f7fc),
  color: .new(0xff344563),
  border: .all(borderColor: .new(0xffc2cddd)),
  onDisabled: .new(opacity: .45),
);

// 仅派生一次内置的可交互外观，实例 style 不参与派生。
final _action = _plain.copyWith(
  cursor: SystemMouseCursors.click,
  userSelect: UserSelect.none,
  onHover: const Style(border: .all(borderColor: .new(0xff2861dd))),
  onTap: const Style(opacity: .8),
  onSelected: const Style(
    bgColor: .new(0xff2861dd),
    color: .new(0xffffffff),
    border: .all(borderColor: .new(0xff2861dd)),
  ),
  onFocusVisible: const Style(outline: .new(outlineWidth: 2, outlineOffset: 2, outlineColor: .new(0xff2861dd))),
  onDisabled: const Style(opacity: .45, cursor: SystemMouseCursors.forbidden),
);
