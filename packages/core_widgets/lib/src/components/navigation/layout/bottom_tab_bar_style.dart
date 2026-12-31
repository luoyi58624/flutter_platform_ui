part of 'index.dart';

const Style _defaultBottomTabBarStyle = .new(height: 56, bgColor: .new(0xffffffff), color: .new(0xff1b2738));

const Style _defaultBottomTabItemStyle = .new(
  onSelected: .new(color: .new(0xff2861dd), bgColor: .new(0xfff4f7fc)),
  onFocusVisible: .new(bgColor: .new(0xffdce8ff)),
  onDisabled: .new(opacity: .36),
);

const Style _defaultBottomTabLabelStyle = .new(fontSize: 12, maxLines: 1, softWrap: false, textOverflow: .ellipsis);
