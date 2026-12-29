import 'package:core_widgets/base_widgets.dart' show Input;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Bind a plain input and echo its value.
class const BaseInputExample({super.key}) extends StatefulWidget {
  @override
  State<BaseInputExample> createState() => _BaseInputExampleState();
}

class _BaseInputExampleState extends State<BaseInputExample> {
  String name = '';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        Input(
          placeholder: 'Your name',
          onChanged: (v) => setState(() => name = v),
        ),
        Div(child: name.isEmpty ? 'Start typing' : 'Hello, $name'),
      ],
    ),
  );
}
