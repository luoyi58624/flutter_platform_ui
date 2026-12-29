import 'package:core_widgets/base_widgets.dart'
    show Button, Form, FormItem, Input;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Bind a field by name.
class const BaseFormExample({super.key}) extends StatefulWidget {
  @override
  State<BaseFormExample> createState() => _BaseFormExampleState();
}

class _BaseFormExampleState extends State<BaseFormExample> {
  final model = <String, dynamic>{'topic': ''};
  String topic = '';

  @override
  Widget build(BuildContext context) => Form(
    model: model,
    labelPosition: .top,
    child: Column(
      mainAxisSize: .min,
      spacing: 10,
      children: [
        const FormItem(
          prop: 'topic',
          label: 'Topic',
          child: Input(placeholder: 'New topic'),
        ),
        Builder(
          builder: (c) => Button(
            onTap: (_) {
              if (Form.of(c).submit()) setState(() => topic = model['topic']);
            },
            child: 'Apply',
          ),
        ),
        Div(child: topic.isEmpty ? 'No topic' : topic),
      ],
    ),
  );
}
