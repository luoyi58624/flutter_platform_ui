import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:material2_ui/material2_ui.dart';

/// 菜单标出当前排序方式，子菜单和星标按钮共享收藏状态。
class PopupMenuPreview extends StatefulWidget {
  const PopupMenuPreview({super.key});

  @override
  State<PopupMenuPreview> createState() => _PopupMenuPreviewState();
}

class _PopupMenuPreviewState extends State<PopupMenuPreview> {
  bool _star = false;
  String _sort = '修改时间';

  void _toggleStar() => setState(() => _star = !_star);

  @override
  Widget build(BuildContext context) {
    final muted = Div.of(context).textColor.withValues(alpha: .66);
    final action = _star ? '取消收藏' : '收藏';
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      spacing: 14,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: .center,
          children: [
            M2PopupMenu(
              menus: [
                for (final sort in ['名称', '修改时间', '大小'])
                  M2MenuItem(title: sort, selected: _sort == sort, onPressed: () => setState(() => _sort = sort)),
                const M2MenuItem.divider(),
                M2MenuItem(
                  title: '更多操作',
                  children: [
                    M2MenuItem(title: action, onPressed: _toggleStar),
                    const M2MenuItem(title: '删除', disabled: true),
                  ],
                ),
              ],
              child: const M2Button(
                key: Key('popup'),
                type: .primary,
                variant: .outline,
                child: Row(
                  mainAxisSize: .min,
                  spacing: 8,
                  children: [
                    Icon(Icons.sort),
                    Flexible(child: Div(child: '排序方式')),
                    Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
            M2IconButton(
              icon: _star ? Icons.star : Icons.star_outline,
              tooltip: action,
              type: .primary,
              onTap: (_) => _toggleStar(),
            ),
          ],
        ),
        Text('当前按$_sort排序', style: .new(color: muted, fontSize: 13)),
      ],
    );
  }
}
