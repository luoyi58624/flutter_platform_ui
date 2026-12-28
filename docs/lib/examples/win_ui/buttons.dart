import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 普通按钮、命令和连续操作。
class WinButtonsExample extends StatefulWidget {
  const WinButtonsExample({super.key});

  @override
  State<WinButtonsExample> createState() => _WinButtonsExampleState();
}

class _WinButtonsExampleState extends State<WinButtonsExample> {
  int copies = 1;
  int? sent;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Wrap(
        crossAxisAlignment: .center,
        spacing: 10,
        children: [
          WinRepeatButton(
            semanticLabel: '减少',
            onPressed: copies > 1 ? () => setState(() => copies--) : null,
            child: const WinIcon(.remove),
          ),
          Text('$copies 份'),
          WinRepeatButton(semanticLabel: '增加', onPressed: () => setState(() => copies++), child: const WinIcon(.add)),
          WinCommandButton(tooltip: '恢复一份', onPressed: () => setState(() => copies = 1), child: const WinIcon(.undo)),
        ],
      ),
      WinTooltip(
        message: '仅模拟提交，不会连接打印机',
        child: WinButton(primary: true, child: '打印', onTap: (_) => setState(() => sent = copies)),
      ),
      if (sent != null) WinInfoBar('已提交 $sent 份', severity: .success, onClose: () => setState(() => sent = null)),
    ],
  );
}
