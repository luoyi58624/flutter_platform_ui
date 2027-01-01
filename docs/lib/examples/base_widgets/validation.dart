import 'package:core_widgets/base_widgets.dart'
    show
        Button,
        Form,
        FormItem,
        FormItemThemeData,
        Tokens,
        Input,
        InputNumber,
        RequiredFormRule;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../cores/start.dart' show CoreExample;

/// Validate, submit and reset a booking.
@Preview(
  name: 'Validate, submit and reset a booking',
  group: 'Base widgets',
  size: .new(640, 344),
)
Widget baseValidation() => const CoreExample(child: BaseValidationExample());

/// Validate, submit and reset a booking.
class const BaseValidationExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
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
            const ReservationFields(),
            ReservationActions(
              onSubmit: () =>
                  result.value = "${model['name']} / ${model['count']}",
              onReset: () => result.value = 'No booking',
            ),
            Div(child: result.value),
          ],
        ),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Bind both inputs to the model provided by the parent form.
class const ReservationFields({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      Div(
        style: .new(
          vars: {
            Tokens.formItem: FormItemThemeData(
              errorStyle: .new(color: .new(0xffca3246)),
            ),
          },
        ),
        child: FormItem(
          prop: 'name',
          label: 'Guest',
          growForError: true,
          child: Input(
            placeholder: 'Name',
            maxLength: 16,
            style: .new(
              padding: .all(9),
              border: .all(borderColor: .new(0xff9eafbf)),
            ),
          ),
        ),
      ),
      FormItem(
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
    ],
  );
}

/// Validate before submitting and reset both the form and receipt.
class const ReservationActions({
  super.key,
  required final VoidCallback onSubmit,
  required final VoidCallback onReset,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final form = Form.of(context);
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
            onSubmit();
          },
          child: 'Reserve',
        ),
        Button(
          style: const .new(padding: .all(10)),
          onTap: (_) {
            form.reset();
            onReset();
          },
          child: 'Reset',
        ),
      ],
    );
  }
}
// #endregion implementation
