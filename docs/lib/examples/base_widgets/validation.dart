import 'package:core_widgets/base_widgets.dart'
    show Button, Form, FormItem, Input, InputNumber, RequiredFormRule;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

/// Validate, submit and reset a booking.
class const BaseValidationExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final model = useMemoized(() => <String, dynamic>{'name': '', 'count': 1});
    final result = useState('No booking');

    return SizedBox(
      width: 320,
      child: Form(
        model: model,
        labelPosition: .top,
        rules: const {
          'name': [RequiredFormRule(message: 'Enter a name')],
        },
        child: Column(
          mainAxisSize: .min,
          spacing: 12,
          crossAxisAlignment: .stretch,
          children: [
            const FormItem(
              prop: 'name',
              label: 'Guest',
              growForError: true,
              errorStyle: .new(color: .new(0xffca3246)),
              child: Input(
                placeholder: 'Name',
                maxLength: 16,
                style: .new(
                  padding: .all(9),
                  border: .all(borderColor: .new(0xff9eafbf)),
                ),
              ),
            ),
            const FormItem(
              prop: 'count',
              label: 'Party size',
              child: InputNumber(
                min: 1,
                max: 6,
                precision: 0,
                style: .new(
                  padding: .all(9),
                  border: .all(borderColor: .new(0xff9eafbf)),
                ),
              ),
            ),
            Builder(
              builder: (c) {
                final form = Form.of(c);
                return Wrap(
                  spacing: 18,
                  children: [
                    Button(
                      style: .new(
                        bgColor: const .new(0xff087565),
                        color: const .new(0xffffffff),
                        padding: const .all(10),
                        borderRadius: .circular(8),
                      ),
                      onTap: (_) {
                        if (!form.submit()) return;
                        result.value = "${model['name']} / ${model['count']}";
                      },
                      child: 'Reserve',
                    ),
                    Button(
                      style: const .new(padding: .all(10)),
                      onTap: (_) {
                        form.reset();
                        result.value = 'No booking';
                      },
                      child: 'Reset',
                    ),
                  ],
                );
              },
            ),
            Div(child: result.value),
          ],
        ),
      ),
    );
  }
}
