import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 普通图标直接给 tooltip；需要长说明、箭头或指定方向时再组合 AndroidTooltip。
class TooltipExample extends StatefulWidget {
  const TooltipExample({super.key});

  @override
  State<TooltipExample> createState() => _TooltipExampleState();
}

class _TooltipExampleState extends State<TooltipExample> {
  // 应用可切换 RTL，但这段说明始终是中文。仅改变正文排版，不改变触发器和箭头方向。
  static const _permissions =
      '链接只允许团队成员查看文件，不允许修改。\n'
      '转发链接不会为团队外的用户开通访问权限。\n'
      '关闭共享后，所有已发出的链接都会失效。';
  final _details = GlobalKey<PopupState>();
  bool _shared = false;
  bool _saved = false;

  /// 提示只作快速预览。单击或键盘激活时提供可持续阅读的同一份说明。
  void _showDetails() {
    _details.currentState?.close(immediate: true);
    AndroidDialog.show<void>(
      context,
      builder: (context) => AndroidDialog(
        title: '链接权限',
        footer: AndroidButton(variant: .text, type: .primary, onTap: (_) => Navigator.pop(context), child: '知道了'),
        child: const Div(
          style: Style(direction: TextDirection.ltr),
          child: _permissions,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '长按或悬停',
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 12,
          children: [
            Icon(Icons.description, color: Div.of(context).primary),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Div(
                    style: const Style(fontWeight: .w600),
                    child: '旅行计划.pdf',
                  ),
                  Div(
                    style: Style(fontSize: 13, color: Div.of(context).textColor.withValues(alpha: .72)),
                    child: _shared ? '团队可查看' : '仅自己可见',
                  ),
                ],
              ),
            ),
          ],
        ),
        const AndroidDivider(),
        Wrap(
          spacing: 12,
          alignment: .start,
          children: [
            MergeSemantics(
              child: AndroidTooltip(
                arrow: true,
                placement: Directionality.of(context) == .rtl ? .left : .right,
                message: _shared ? '关闭共享后已有链接将失效' : '开启共享后团队成员可通过链接查看',
                child: AndroidIconButton(
                  key: const Key('share-file'),
                  icon: Icons.share,
                  type: _shared ? .primary : null,
                  semanticLabel: _shared ? '关闭共享' : '开启共享',
                  onTap: (_) => setState(() => _shared = !_shared),
                ),
              ),
            ),
            AndroidIconButton(
              icon: Icons.file_download,
              tooltip: '查看下载大小',
              onTap: (_) => AndroidToast.show(context, '文件大小 2.4 MB'),
            ),
            AndroidIconButton(
              icon: Icons.print,
              tooltip: '查看打印范围',
              onTap: (_) => AndroidToast.show(context, '打印范围：全部 8 页'),
            ),
            AndroidIconButton(
              icon: _saved ? Icons.star : Icons.star_border,
              tooltip: _saved ? '取消收藏' : '收藏文件',
              type: _saved ? .primary : null,
              onTap: (_) => setState(() => _saved = !_saved),
            ),
          ],
        ),
        const AndroidDivider(),
        Wrap(
          children: [
            AndroidTooltip(
              popupKey: _details,
              arrow: true,
              style: const Style(direction: TextDirection.ltr, bgColor: Color(0xff616161)),
              message: _permissions,
              child: AndroidButton(
                key: const Key('link-permissions'),
                variant: .text,
                type: .primary,
                onTap: (_) => _showDetails(),
                child: '查看链接权限',
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
