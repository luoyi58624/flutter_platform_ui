import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 轻提示、底部消息和文件操作共存；消息可撤销归档，但不是文件状态的持有者。
class FeedbackExample extends StatefulWidget {
  const FeedbackExample({super.key});

  @override
  State<FeedbackExample> createState() => _FeedbackExampleState();
}

class _FeedbackExampleState extends State<FeedbackExample> {
  final _preview = GlobalKey<PopupState>();
  String _sort = '修改时间';
  bool _favorite = false;
  bool _archived = false;
  NoticeController? _archiveNotice;

  void _toggleFavorite() {
    setState(() => _favorite = !_favorite);
    AndroidToast.show(context, _favorite ? '已添加到收藏' : '已取消收藏');
  }

  void _undoArchive() {
    if (!mounted) return;
    setState(() => _archived = false);
    _archiveNotice?.close();
    _archiveNotice = null;
  }

  void _archive() {
    setState(() => _archived = true);
    _archiveNotice = AndroidMessage.show(
      context,
      Row(
        children: [
          Expanded(child: Div(child: '旅行计划.pdf 已归档')),
          AndroidButton(variant: .text, onTap: (_) => _undoArchive(), child: '撤销'),
        ],
      ),
      duration: Duration.zero,
    );
  }

  @override
  void dispose() {
    _archiveNotice?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '反馈提示',
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Div(
          style: Style(fontSize: 14, fontWeight: .w600),
          child: '轻提示',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AndroidButton(type: .primary, onTap: (_) => AndroidToast.show(context, '操作成功'), child: '短提示'),
            AndroidButton(variant: .outline, onTap: (_) => AndroidToast.show(context, '有一条待办提醒'), child: '待办提醒'),
          ],
        ),
        AndroidDivider(),
        Div(
          style: Style(fontSize: 14, fontWeight: .w600),
          child: '底部消息',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AndroidButton(variant: .outline, onTap: (_) => AndroidMessage.show(context, '草稿已保存'), child: '默认'),
            for (final (type, label, message) in [
              (ThemeType.primary, '主色', '正在同步文件'),
              (ThemeType.info, '信息', '有两条新消息'),
              (ThemeType.success, '成功', '文件已上传'),
              (ThemeType.warning, '警告', '存储空间不足'),
              (ThemeType.error, '错误', '连接超时，请稍后重试'),
            ])
              AndroidButton(
                variant: .outline,
                type: type,
                onTap: (_) => AndroidMessage.show(context, message, type: type),
                child: label,
              ),
            AndroidButton(
              variant: .text,
              onTap: (_) => _archived ? _undoArchive() : _archive(),
              child: _archived ? '移出归档' : '归档文件',
            ),
          ],
        ),
        AndroidDivider(),
        Div(
          style: Style(fontSize: 14, fontWeight: .w600),
          child: '自定义浮层',
        ),
        Popup(
          key: _preview,
          triggers: {.click},
          dismissOn: {.outsidePress, .escape},
          placement: PopupPlacement.bottomLeading(context),
          offset: Offset(0, 6),
          builder: (context) => AndroidCard(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                mainAxisSize: .min,
                spacing: 8,
                children: [
                  Div(child: '旅行计划.pdf · 2.4 MB'),
                  AndroidButton(variant: .text, onTap: (_) => Popup.of(context).close(), child: '收起预览'),
                ],
              ),
            ),
          ),
          child: AndroidButton(variant: .outline, child: '文件预览'),
        ),
        AndroidDivider(),
        Div(
          style: Style(fontSize: 14, fontWeight: .w600),
          child: '排序',
        ),
        AndroidDropdown(
          builder: (context) => AndroidMenu.popup(
            context,
            items: [
              for (final sort in ['名称', '修改时间', '大小'])
                AndroidMenuItem(title: sort, selected: _sort == sort, onPressed: () => setState(() => _sort = sort)),
            ],
          ),
          child: Div(
            style: Style(minHeight: 48, padding: .symmetric(horizontal: 12)),
            child: Row(
              spacing: 12,
              children: [
                Icon(Icons.tune),
                Expanded(child: Div(child: '按$_sort排序')),
                Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
        AndroidDivider(),
        Div(
          style: Style(fontSize: 14, fontWeight: .w600),
          child: '长按或右键',
        ),
        AndroidContextMenu(
          triggers: {.longPress, .rightClick},
          menus: [
            AndroidMenuItem(
              title: _favorite ? '取消收藏' : '添加到收藏',
              leading: _favorite ? Icons.star : Icons.star_border,
              onPressed: _toggleFavorite,
            ),
            AndroidMenuItem(
              title: '查看详情',
              leading: Icons.description,
              onPressed: () => AndroidMessage.show(context, '旅行计划.pdf · 2.4 MB'),
            ),
          ],
          child: Div(
            key: ValueKey('feedback-file'),
            style: Style(
              minHeight: 56,
              padding: .symmetric(horizontal: 12),
              bgColor: Div.of(context).primary.withValues(alpha: .08),
              borderRadius: .circular(4),
            ),
            child: Row(
              spacing: 12,
              children: [
                Icon(_archived ? Icons.archive : Icons.description),
                Expanded(child: Div(child: _archived ? '归档 / 旅行计划.pdf' : '旅行计划.pdf')),
                Icon(_favorite ? Icons.star : Icons.star_border, color: Div.of(context).primary),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
