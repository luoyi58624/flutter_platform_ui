import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 选择份数与加入清单。
class M2ButtonsExample extends StatefulWidget {
  const M2ButtonsExample({super.key});

  @override
  State<M2ButtonsExample> createState() => _M2ButtonsExampleState();
}

class _M2ButtonsExampleState extends State<M2ButtonsExample> {
  int copies = 1;
  int total = 0;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      M2ButtonGroup<int>.single(
        value: copies,
        onChanged: (v) {
          if (v != null) setState(() => copies = v);
        },
        items: [for (var n = 1; n <= 3; n++) .new(value: n, child: '$n 份')],
      ),
      Wrap(
        crossAxisAlignment: .center,
        spacing: 8,
        children: [
          M2Button(
            type: .primary,
            child: '加入清单',
            onTap: (_) => setState(() => total += copies),
          ),
          M2IconButton(
            icon: Icons.undo,
            tooltip: '减一份',
            disabled: total == 0,
            onTap: (_) => setState(() => total--),
          ),
          M2Button(
            variant: .text,
            disabled: total == 0,
            child: '清空',
            onTap: (_) => setState(() => total = 0),
          ),
        ],
      ),
      Text('清单共 $total 份'),
    ],
  );
}
