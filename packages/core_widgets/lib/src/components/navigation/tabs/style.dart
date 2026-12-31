part of 'tabs.dart';

const Style _defaultTabStyle = .new(
  borderRadius: .all(.circular(6)),
  onSelected: .new(color: .new(0xff2861dd), bgColor: .new(0xfff4f7fc)),
  onHover: .new(bgColor: .new(0xfff4f7fc), color: .new(0xff2861dd)),
  onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: -2, outlineColor: .new(0xff2861dd))),
  onDisabled: .new(opacity: .4),
);
