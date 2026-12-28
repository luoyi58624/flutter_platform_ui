part of 'index.dart';

/// 纵向排列列表项，不绘制卡面，也不添加首尾留白。
///
/// 通过 [itemStyle] 统一行高、留白和交互样式。需要分割线时可传入
/// `divider: const Divider()`，或用 `Padding` 包裹分割线来自定义缩进。
class const ListGroup({
  super.key,

  /// 按显示顺序排列的行，支持 [ListTile] 及其外部封装。重排时为每行指定稳定的键。
  required final List<Widget> children,

  /// 仅应用于直属行，单行的 [ListTile.style] 优先。
  final Style? itemStyle,

  /// 组内前缀、正文、后缀之间的水平间距。
  final double spacing = 0,

  /// 统一前缀槽宽度，未提供前缀的行也占位。省略时各行按内容布局。
  final double? leadingWidth,

  /// 叠在相邻行之间的组件，不占行高，不拦截点击。默认不绘制。
  final Widget? divider,
}) extends StatelessWidget {
  /// 读取并订阅当前列表行所属组的行样式、间距和前缀宽度。
  ///
  /// 供品牌封装在创建 [ListTile] 前合并默认值。行内嵌套的控件不继承外组，
  /// 在行的标题、前缀或后缀中调用时返回 null，除非重新建立了分组。
  static ListGroup? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_ListScope>()?.group;

  @override
  Widget build(BuildContext context) => _ListScope(
    group: this,
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: divider == null
          ? children
          : [
              for (final (index, tile) in children.indexed)
                Stack(
                  key: tile.key == null ? null : ValueKey(tile.key),
                  fit: .passthrough,
                  children: [
                    tile,
                    if (index < children.length - 1)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Div(
                          style: const .new(pointerEvents: .ignore),
                          child: divider,
                        ),
                      ),
                  ],
                ),
            ],
    ),
  );
}

/// 允许外部封装列表项。行消费组配置后，向自己的内容提供空作用域。
class _ListScope extends InheritedWidget {
  const _ListScope({this.group, required super.child});

  final ListGroup? group;

  @override
  bool updateShouldNotify(_ListScope oldWidget) =>
      group?.itemStyle != oldWidget.group?.itemStyle ||
      group?.spacing != oldWidget.group?.spacing ||
      group?.leadingWidth != oldWidget.group?.leadingWidth;
}
