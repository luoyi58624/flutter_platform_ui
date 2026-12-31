import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 四向文件筛选与三种嵌套滚动交接，关闭时不提交草稿。
class DrawerExample extends StatefulWidget {
  const DrawerExample({super.key});

  @override
  State<DrawerExample> createState() => _DrawerExampleState();
}

class _DrawerExampleState extends State<DrawerExample> {
  static const _options = [
    '文档',
    '图片',
    '视频',
    '音频',
    '电子表格',
    '演示文稿',
    'PDF',
    '纯文本',
    'Markdown',
    '电子书',
    '压缩包',
    '安装包',
    '磁盘镜像',
    '源代码',
    '脚本',
    '配置文件',
    '日志',
    '数据库',
    '字体',
    '矢量图',
    '设计稿',
    '动画',
    '3D 模型',
    '字幕',
    '播放列表',
    '邮件',
    '联系人',
    '日历',
    '网页',
    '备份文件',
  ];
  List<String> _types = ['文档'];

  Future<void> _filter(AxisDirection placement, [DrawerScrollMode mode = .locked]) async {
    var draft = _types;
    final result = await AndroidDrawer.show<List<String>>(
      context,
      placement: placement,
      nestedScrollMode: mode,
      style: Style(height: axisDirectionToAxis(placement) == Axis.vertical ? '60%' : null),
      child: SafeArea(
        minimum: EdgeInsets.symmetric(vertical: 16),
        child: Builder(
          builder: (context) => Column(
            crossAxisAlignment: .stretch,
            spacing: 12,
            children: [
              Div(
                style: Style(fontSize: 20, fontWeight: .w600, padding: .symmetric(horizontal: 16)),
                child: '筛选文件类型',
              ),
              Expanded(
                child: AndroidCheckboxGroup<String>(
                  value: _types,
                  onChanged: (value) => draft = value,
                  child: Builder(
                    builder: (context) {
                      final group = AndroidCheckboxGroup.of(context);
                      return Scroll(
                        primary: false,
                        children: [
                          for (final type in _options)
                            AndroidListTile(
                              title: type,
                              selected: group.hasElement(type),
                              trailing: AndroidCheckbox<String>(value: type),
                              onTap: (_) => group.modelValue = type,
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  alignment: .end,
                  spacing: 8,
                  children: [
                    AndroidButton(variant: .text, onTap: (_) => Navigator.of(context).pop(), child: '取消'),
                    AndroidButton(type: .primary, onTap: (_) => Navigator.of(context).pop(draft), child: '应用'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => _types = result);
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '文件筛选',
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Div(child: _types.isEmpty ? '全部类型' : _types.join('、')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (placement, label) in [
              (AxisDirection.left, '左侧'),
              (AxisDirection.right, '右侧'),
              (AxisDirection.up, '顶部'),
              (AxisDirection.down, '底部'),
            ])
              AndroidButton(variant: .outline, onTap: (_) => _filter(placement), child: label),
          ],
        ),
        AndroidDivider(),
        Div(child: '底部抽屉 · 嵌套滚动'),
        Div(child: '用手指上下拖动列表，比较到达边界后抽屉和列表如何衔接。鼠标滚轮只滚动列表。'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (mode, label) in [
              (DrawerScrollMode.locked, '松手切换（默认）'),
              (DrawerScrollMode.continuous, '双向连续'),
              (DrawerScrollMode.expandThenScroll, '仅展开连续'),
            ])
              AndroidButton(variant: .outline, onTap: (_) => _filter(.down, mode), child: label),
          ],
        ),
      ],
    ),
  );
}
