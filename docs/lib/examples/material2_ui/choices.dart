import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 单选、多选与标签筛选。
class M2ChoicesExample extends StatefulWidget {
  const M2ChoicesExample({super.key});

  @override
  State<M2ChoicesExample> createState() => _M2ChoicesExampleState();
}

class _M2ChoicesExampleState extends State<M2ChoicesExample> {
  String mode = '线上';
  List<String> topics = [];
  List<String> days = [];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      M2GroupBox(
        title: '参与方式',
        child: M2RadioGroup<String>(
          value: mode,
          onChanged: (v) {
            if (v != null) setState(() => mode = v);
          },
          child: const Wrap(
            children: [
              M2Radio<String>(label: '线上'),
              M2Radio<String>(label: '线下'),
            ],
          ),
        ),
      ),
      M2CheckboxGroup<String>(
        value: topics,
        onChanged: (v) => setState(() => topics = v),
        child: const Wrap(
          children: [
            M2Checkbox<String>(label: '设计'),
            M2Checkbox<String>(label: '开发'),
          ],
        ),
      ),
      M2TagGroup<String>(
        value: days,
        max: 2,
        onChanged: (v) => setState(() => days = v),
        child: const Wrap(
          spacing: 6,
          children: [
            M2Tag(label: '周五'),
            M2Tag(label: '周六'),
            M2Tag(label: '周日'),
          ],
        ),
      ),
      Text(
        [mode, ...topics, ...days].join(' · '),
        style: const .new(textAlign: .center),
      ),
    ],
  );
}
