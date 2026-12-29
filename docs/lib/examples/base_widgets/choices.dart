import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, Tag;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Radio, checkbox and toggle tag.
class const BaseChoicesExample({super.key}) extends StatefulWidget {
  @override
  State<BaseChoicesExample> createState() => _BaseChoicesExampleState();
}

class _BaseChoicesExampleState extends State<BaseChoicesExample> {
  bool tagged = false;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      Radio(
        builder: (context) => Div(
          child: Div.of(context).isSelected ? '(o) Express' : '( ) Express',
        ),
      ),
      Checkbox(
        builder: (_, checked) =>
            Div(child: checked == true ? '[x] Gift' : '[ ] Gift'),
      ),
      Tag.toggle(
        label: tagged ? 'Priority: on' : 'Priority: off',
        onChanged: (v) => setState(() => tagged = v),
      ),
    ],
  );
}
