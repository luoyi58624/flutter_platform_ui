import 'package:core_widgets/base_widgets.dart' show Select;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Plain single choice.
class const BaseSelectExample({super.key}) extends StatefulWidget {
  @override
  State<BaseSelectExample> createState() => _BaseSelectExampleState();
}

class _BaseSelectExampleState extends State<BaseSelectExample> {
  String city = 'Bath';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 188,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        Select<String>(
          value: city,
          optionExtent: 36,
          options: const [
            .new(value: 'Bath'),
            .new(value: 'York'),
            .new(value: 'Ely', disabled: true),
          ],
          onChanged: (v) => setState(() => city = v!),
        ),
        Div(child: 'To: $city'),
      ],
    ),
  );
}
