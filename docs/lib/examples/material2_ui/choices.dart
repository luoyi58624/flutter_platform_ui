import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Combine radio buttons, checkboxes and tags.
class M2ChoicesExample extends StatefulWidget {
  const M2ChoicesExample({super.key});

  @override
  State<M2ChoicesExample> createState() => _M2ChoicesExampleState();
}

class _M2ChoicesExampleState extends State<M2ChoicesExample> {
  String mode = 'Online';
  List<String> topics = [];
  List<String> days = [];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      M2GroupBox(
        title: 'Join',
        child: M2RadioGroup<String>(
          value: mode,
          onChanged: (v) {
            if (v != null) setState(() => mode = v);
          },
          child: const Wrap(
            children: [
              M2Radio<String>(label: 'Online'),
              M2Radio<String>(label: 'Local'),
            ],
          ),
        ),
      ),
      M2CheckboxGroup<String>(
        value: topics,
        onChanged: (v) => setState(() => topics = v),
        child: const Wrap(
          children: [
            M2Checkbox<String>(label: 'Design'),
            M2Checkbox<String>(label: 'Code'),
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
            M2Tag(label: 'Fri'),
            M2Tag(label: 'Sat'),
            M2Tag(label: 'Sun'),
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
