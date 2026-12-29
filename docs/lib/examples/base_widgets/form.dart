import 'package:core_widgets/base_widgets.dart'
    show Button, Form, FormItem, Input;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../cores/start.dart' show CoreExample;

/// Bind a field by name.
@Preview(
  name: 'Bind a field by name',
  group: 'Base widgets',
  size: .new(640, 206),
)
Widget baseForm() => const CoreExample(child: BaseFormExample());

/// Bind a field by name.
class const BaseFormExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final model = useMemoized(() => <String, dynamic>{'topic': ''});
    final topic = useState('');

    return Form(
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
                if (Form.of(c).submit()) topic.value = model['topic'];
              },
              child: 'Apply',
            ),
          ),
          Div(child: topic.value.isEmpty ? 'No topic' : topic.value),
        ],
      ),
    );
    // #endregion usage
  }
}
