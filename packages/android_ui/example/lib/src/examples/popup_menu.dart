import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 文件操作直接更新当前列表，可对比同一行尾锚点的全部方位与覆盖策略。
class PopupMenuExample extends StatefulWidget {
  const PopupMenuExample({super.key});

  @override
  State<PopupMenuExample> createState() => _PopupMenuExampleState();
}

class _PopupMenuExampleState extends State<PopupMenuExample> {
  static final _options = [
    for (final placement in PopupPlacement.values)
      SelectOption(
        value: placement,
        label: switch (placement) {
          .top => '上方居中',
          .topStart => '上方靠左',
          .topEnd => '上方靠右',
          .bottom => '下方居中',
          .bottomStart => '下方靠左',
          .bottomEnd => '下方靠右',
          .left => '左侧居中',
          .leftStart => '左侧靠上',
          .leftEnd => '左侧靠下',
          .right => '右侧居中',
          .rightStart => '右侧靠上',
          .rightEnd => '右侧靠下',
          .center => '居中',
        },
      ),
  ];
  final _files = [
    (title: '会议纪要', info: '文档 · 480 KB', icon: Icons.description),
    (title: '项目排期', info: '表格 · 1.2 MB', icon: Icons.grid_on),
  ];
  final _favorites = <String>{};
  String? _moving;
  PopupPlacement _placement = .bottom;
  bool _overlapTarget = false;

  /// 菜单数据与列表内容共用同一份收藏状态，移动后焦点随文件而不是随行号恢复。
  Widget _file(BuildContext context, int index) {
    final file = _files[index];
    final favorite = _favorites.contains(file.title);
    final tile = AndroidListTile(
      leading: favorite ? Icon(Icons.star, color: Div.of(context).primary) : file.icon,
      title: file.title,
      subtitle: file.info,
      trailing: AndroidPopupMenu(
        placement: _placement,
        overlapTarget: _overlapTarget,
        style: const .new(style: .new(minWidth: 168)),
        menus: [
          AndroidMenuItem(
            title: favorite ? '取消收藏' : '收藏',
            leading: favorite ? Icons.star_border : Icons.star,
            onPressed: () => setState(() {
              if (favorite) {
                _favorites.remove(file.title);
              } else {
                _favorites.add(file.title);
              }
            }),
          ),
          AndroidMenuItem(
            title: index == 0 ? '下移' : '上移',
            leading: index == 0 ? Icons.arrow_downward : Icons.arrow_upward,
            onPressed: () => setState(() {
              _moving = file.title;
              _files.insert(index == 0 ? 1 : 0, _files.removeAt(index));
            }),
          ),
        ],
        child: AndroidIconButton(icon: Icons.more_vert, tooltip: '${file.title}的操作'),
      ),
    );
    // 用行高作位移单位。列表顺序立即更新，已打开过的按钮和焦点仍属于同一个文件。
    return TweenAnimationBuilder<double>(
      key: ValueKey(file.title),
      tween: Tween(end: index.toDouble()),
      duration: MediaQuery.disableAnimationsOf(context) ? .zero : const .new(milliseconds: 180),
      curve: Curves.fastOutSlowIn,
      builder: (_, position, child) {
        final offset = position - index;
        // 移动的文件始终清晰；让位行只在两端显现，避免交叉时两组文字叠在一起。
        final edge = (offset.abs() - .5).abs();
        final opacity = file.title == _moving ? 1.0 : const Interval(.3, .5).transform(edge);
        return FractionalTranslation(
          translation: .new(0, offset),
          child: IgnorePointer(
            ignoring: opacity < 1,
            child: Div(
              style: .new(opacity: opacity),
              child: child,
            ),
          ),
        );
      },
      child: tile,
    );
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '最近文件',
    inset: false,
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        for (var i = 0; i < _files.length; i++) _file(context, i),
        const AndroidDivider(),
        const Div(
          style: .new(padding: .fromLTRB(16, 16, 16, 8), fontWeight: .w500),
          child: '菜单位置',
        ),
        Padding(
          padding: const .symmetric(horizontal: 16),
          child: AndroidSelect<PopupPlacement>(
            value: _placement,
            options: _options,
            onChanged: (value) {
              if (value != null) setState(() => _placement = value);
            },
          ),
        ),
        AndroidSwitch.tile(
          title: _placement == .center ? '居中时始终覆盖' : '覆盖目标',
          value: _placement == .center || _overlapTarget,
          disabled: _placement == .center,
          onChanged: (value) => setState(() => _overlapTarget = value),
        ),
      ],
    ),
  );
}
