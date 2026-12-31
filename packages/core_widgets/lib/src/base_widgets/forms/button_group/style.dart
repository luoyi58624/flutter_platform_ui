part of 'button_group.dart';

const _defaultItem = Style(
  minWidth: 48,
  minHeight: 36,
  alignment: .center,
  widthFactor: 1,
  heightFactor: 1,
  userSelect: .none,
  cursor: SystemMouseCursors.click,
  bgColor: .new(0xfff4f7fc),
  color: .new(0xff24324a),
  onHover: .new(bgColor: .new(0xffe5edff)),
  onSelected: .new(bgColor: .new(0xff2861dd), color: .new(0xffffffff), iconColor: .new(0xffffffff)),
  onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
  onFocusVisible: .new(outline: .new(outlineColor: .new(0xff24324a), outlineWidth: 2, outlineOffset: -3)),
);

// 自定义组件自行管理内容区域，普通文字需要为相邻按钮留出间距。
final _textItem = _defaultItem.copyWith(padding: const EdgeInsets.symmetric(horizontal: 10));

extension _ButtonGroupStyle<T> on ButtonGroup<T> {
  /// 自绘行自行处理组边缘，不追加默认圆角。
  Style? _containerStyle(ButtonThemeData? theme) {
    final rounded = theme?.rounded ?? (inheritTheme && itemStyleBuilder == null ? 6.0 : null);
    return rounded == null ? null : .new(borderRadius: .circular(rounded), clipBehavior: .antiAlias);
  }

  Style _presetItemStyle(ButtonThemeData? theme) => .new(
    alignment: .center,
    widthFactor: 1,
    heightFactor: 1,
    minHeight: theme?.heightFor(block: block),
    fontSize: theme?.fontSize,
    iconSize: theme?.iconSize,
    bgColor: theme?.bgColor,
    border: theme?.border,
  );
}
