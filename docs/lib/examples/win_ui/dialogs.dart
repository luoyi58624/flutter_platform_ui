import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 重命名与查看属性。
class WinDialogsExample extends StatefulWidget {
  const WinDialogsExample({super.key});

  @override
  State<WinDialogsExample> createState() => _WinDialogsExampleState();
}

class _WinDialogsExampleState extends State<WinDialogsExample> {
  String name = '旅行笔记';

  Future<void> rename() async {
    final next = await WinDialog.prompt(
      context,
      title: '重命名',
      message: '输入新名称',
      initialValue: name,
      maxLength: 14,
      validate: (v) => v.trim().isEmpty ? '名称不能为空' : null,
    );
    if (mounted && next != null) setState(() => name = next.trim());
  }

  void properties() {
    WinDialog.show<bool>(
      context,
      builder: (_) => WinPropertySheet<int>(
        title: '文件属性',
        height: 168,
        tabs: [
          .new(value: 1, label: '常规', child: WinPropertyRow('名称', name)),
          const .new(value: 2, label: '详细信息', child: WinPropertyRow('类型', '文本文档')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Text(name),
      WinCommandLink(title: '重命名', note: '名称不能为空', onPressed: rename),
      WinButton(child: '属性', onTap: (_) => properties()),
    ],
  );
}
