import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 从抽屉选择并确认。
class M2OverlaysExample extends StatefulWidget {
  const M2OverlaysExample({super.key});

  @override
  State<M2OverlaysExample> createState() => _M2OverlaysExampleState();
}

class _M2OverlaysExampleState extends State<M2OverlaysExample> {
  String folder = '收件箱';

  Future<void> move() async {
    final target = await M2Drawer.show<String>(
      context,
      child: Builder(
        builder: (context) => Column(
          children: [
            for (final name in ['收件箱', '工作', '个人'])
              M2ListTile(
                title: name,
                selected: name == folder,
                onTap: (_) => Navigator.pop(context, name),
              ),
          ],
        ),
      ),
    );
    if (!mounted || target == null || target == folder) return;
    final confirmed = await M2DialogConfirm.show(
      context,
      title: '移动邮件',
      child: '要移到「$target」吗？',
      confirmText: '移动',
    );
    if (mounted && confirmed) setState(() => folder = target);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Text('当前位置：$folder'),
      M2Button(type: .primary, child: '移动到…', onTap: (_) => move()),
    ],
  );
}
