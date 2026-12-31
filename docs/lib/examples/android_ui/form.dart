import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Validate a form.
@Preview(name: 'Validate a form', group: 'Material 2', size: .new(640, 406))
Widget m2Form() => const AndroidStartExample(child: AndroidFormExample());

/// Validate a registration before submitting.
class AndroidFormExample extends HookWidget {
  const AndroidFormExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final model = useMemoized(() => <String, dynamic>{'name': '', 'seats': 1});
    final receipt = useState<String?>(null);

    return AndroidForm(
      model: model,
      labelPosition: .top,
      rules: const {
        'name': [RequiredFormRule(message: 'Name required')],
      },
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 8,
        children: [
          const RegistrationFields(),
          RegistrationActions(
            onSubmit: () =>
                receipt.value = "${model['name']} · Seats: ${model['seats']}",
            onReset: () => receipt.value = null,
          ),
          Text(
            receipt.value == null ? 'Not sent' : 'Sent: ${receipt.value}',
            style: const .new(maxLines: 1, textOverflow: .ellipsis),
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Bind both inputs to the model provided by the parent form.
class const RegistrationFields({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 8,
    children: [
      AndroidFormItem(
        prop: 'name',
        label: 'Name',
        child: AndroidInput(
          placeholder: 'Your name',
          maxLength: 12,
          clearable: true,
        ),
      ),
      AndroidFormItem(
        prop: 'seats',
        label: 'Seats',
        child: AndroidInputNumber(min: 1, max: 6, precision: 0),
      ),
    ],
  );
}

/// Validate before submitting and reset both the form and receipt.
class const RegistrationActions({
  super.key,
  required final VoidCallback onSubmit,
  required final VoidCallback onReset,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final form = AndroidForm.of(context);
    return Wrap(
      spacing: 8,
      children: [
        AndroidButton(
          type: .primary,
          child: 'Join',
          onTap: (_) {
            if (!form.submit()) return;
            onSubmit();
          },
        ),
        AndroidButton(
          variant: .outline,
          child: 'Reset',
          onTap: (_) {
            form.reset();
            onReset();
          },
        ),
      ],
    );
  }
}
// #endregion implementation
