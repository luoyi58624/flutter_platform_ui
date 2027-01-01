import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;
import 'package:ios_ui/ios_ui.dart';

/// Validate and reset a small booking form.
@Preview(name: 'Booking form', group: 'iOS', size: .new(396, 458))
Widget iosForm() => const IosApp(
  initialRoute: '/',
  home: IosPageScaffold(child: _Booking()),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosForm()));
}

class _Booking extends HookWidget {
  const _Booking();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final key = useMemoized(GlobalKey<FormState>.new);
    final data = useMemoized(
      () => <String, dynamic>{'name': '', 'notify': true},
    );
    final saved = useState('');

    void save() {
      if (key.currentState!.submit()) saved.value = 'Saved: ${data['name']}';
    }

    return Form(
      key: key,
      model: data,
      rules: const {
        'name': [RequiredFormRule(message: 'Enter a name')],
      },
      child: Scroll(
        padding: const .symmetric(vertical: 14),
        spacing: 16,
        children: [
          const IosFormSection.insetGrouped(
            header: 'Booking',
            children: [
              FormItem(
                prop: 'name',
                label: 'Name',
                child: Input(
                  placeholder: 'Full name',
                  themeData: IosInputThemeData(
                    clearable: true,
                    clearButtonLabel: 'Clear',
                  ),
                ),
              ),
              FormItem(
                prop: 'notify',
                child: Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .start,
                  spacing: 3,
                  children: [
                    Checkbox.toggle(label: 'Remind me'),
                    Div(
                      style: .new(fontSize: 13),
                      child: 'One day before the trip.',
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const .symmetric(horizontal: 16),
            child: Column(
              spacing: 8,
              children: [
                Button(
                  variant: .flat,
                  block: true,
                  onTap: (_) => save(),
                  child: 'Save',
                ),
                Button(
                  onTap: (_) {
                    key.currentState!.reset();
                    saved.value = '';
                  },
                  child: 'Reset',
                ),
                if (saved.value.isNotEmpty) Div(child: saved.value),
              ],
            ),
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
