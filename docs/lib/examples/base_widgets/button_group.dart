import 'package:core_widgets/base_widgets.dart' show ButtonGroup;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Commands and single selection.
class const BaseButtonGroupExample({super.key}) extends StatefulWidget {
  @override
  State<BaseButtonGroupExample> createState() => _BaseButtonGroupExampleState();
}

class _BaseButtonGroupExampleState extends State<BaseButtonGroupExample> {
  String align = 'Left';
  int size = 16;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      ButtonGroup<int>(
        items: [
          for (final n in [14, 18, 22])
            .new(
              value: n,
              child: '  $n  ',
              onPressed: () => setState(() => size = n),
            ),
        ],
      ),
      ButtonGroup<String>.single(
        value: align,
        onChanged: (v) => setState(() => align = v!),
        items: [
          for (final label in ['Left', 'Center', 'Right'])
            .new(value: label, child: '  $label  '),
        ],
      ),
      Div(
        style: .new(
          width: 206,
          alignment: align == 'Left'
              ? .centerLeft
              : align == 'Right'
              ? .centerRight
              : .center,
          fontSize: size.toDouble(),
        ),
        child: '$align / $size',
      ),
    ],
  );
}
