part of 'tree.dart';

const _defaultStyle = TreeStyle(
  tree: .new(
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: -2, outlineColor: .new(0xff2861dd))),
  ),
  row: .new(
    userSelect: .none,
    borderRadius: .all(.circular(6)),
    onHover: .new(bgColor: .new(0xfff4f7fc)),
    onSelected: .new(bgColor: .new(0xffe8efff), color: .new(0xff2861dd)),
    onDisabled: .new(opacity: .45),
  ),
);

/// 溢出策略不从外层 Div 继承，按策略复用单行样式，避免每个节点另建 Style。
final _labelStyles = {
  for (final overflow in TextOverflow.values) overflow: Style(softWrap: false, maxLines: 1, textOverflow: overflow),
};

extension on _TreeViewState {
  Style get _labelStyle =>
      _labelStyles[_style.row.textOverflow ?? _style.tree.textOverflow] ?? const .new(softWrap: false, maxLines: 1);

  /// 初始箭头跟随阅读方向，展开时始终转向下方。
  Style _expandMotion(bool expanded, TextDirection direction) => .new(
    transform: expanded ? .rotate(direction == .rtl ? -math.pi / 2 : math.pi / 2) : null,
    transition: const [.field(.transform, .new(milliseconds: 150), Curves.easeOut)],
  );

  /// 从展开按钮内部读取颜色，使自定义按钮的文字颜色也作用于箭头。
  Style _expandIconStyle(BuildContext context, Style expand) {
    final size = expand.iconSize ?? 12.0;
    return .new(
      width: size,
      height: size,
      iconSize: size,
      iconColor: expand.iconColor ?? Div.of(context).textStyle.color,
      alignment: .center,
    );
  }
}
