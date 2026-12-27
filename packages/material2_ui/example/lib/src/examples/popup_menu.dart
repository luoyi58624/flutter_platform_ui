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
  PopupPlacement _placement = .bottom;
  bool _overlapTarget = false;

  /// 菜单数据与列表内容共用同一份收藏状态，移动后焦点随文件而不是随行号恢复。
  Widget _file(BuildContext context, int index) {
    final file = _files[index];
    final favorite = _favorites.contains(file.title);
    return M2ListTile(
      key: ValueKey(file.title),
      style: const Style(padding: .symmetric(horizontal: 4, vertical: 8)),
      leading: favorite ? Icon(Icons.star, color: Div.of(context).primary) : file.icon,
      title: file.title,
      subtitle: file.info,
      trailing: M2PopupMenu(
        placement: _placement,
        overlapTarget: _overlapTarget,
        style: const MenuStyle(style: Style(minWidth: 160)),
        menus: [
          M2MenuItem(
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
          M2MenuItem(
            title: index == 0 ? '下移' : '上移',
            leading: index == 0 ? Icons.arrow_downward : Icons.arrow_upward,
            onPressed: () => setState(() => _files.insert(index == 0 ? 1 : index - 1, _files.removeAt(index))),
          ),
        ],
        child: M2IconButton(
          icon: Icons.more_vert,
          tooltip: '${file.title}的操作',
          style: const Style(width: 48, height: 48),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '最近文件',
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        for (var i = 0; i < _files.length; i++) _file(context, i),
        const M2Divider(size: 24),
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Div(child: '菜单位置'),
        ),
        M2Select<PopupPlacement>(
          value: _placement,
          options: _options,
          onChanged: (value) {
            if (value != null) setState(() => _placement = value);
          },
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              Expanded(child: Div(child: _placement == .center ? '居中时始终覆盖' : '覆盖目标')),
              M2Switch(
                value: _placement == .center || _overlapTarget,
                disabled: _placement == .center,
                onChanged: (value) => setState(() => _overlapTarget = value),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
