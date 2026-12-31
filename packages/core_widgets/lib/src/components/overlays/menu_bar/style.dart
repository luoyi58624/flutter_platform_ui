part of 'menu_bar.dart';

extension _MenuBarItemStyle on MenuBarItemState {
  /// 展开态由当前分支决定，不占用业务选中状态。
  Style get _defaultStyle => .new(
    minHeight: 40,
    widthFactor: 1,
    heightFactor: 1,
    padding: .symmetric(horizontal: 12),
    alignment: .center,
    userSelect: .none,
    borderRadius: .circular(6),
    color: expanded ? const .new(0xff2861dd) : null,
    bgColor: expanded ? const .new(0xfff4f7fc) : null,
    onHover: const .new(bgColor: .new(0xfff4f7fc), color: .new(0xff2861dd)),
    onFocusVisible: const .new(bgColor: .new(0xffdce8ff), color: .new(0xff2861dd)),
    onDisabled: const .new(opacity: .4),
  );
}
