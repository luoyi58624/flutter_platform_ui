import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Editable;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter/widget_previews.dart' show Preview;

import 'start.dart' show CoreExample;

/// Single-line fields.
@Preview(name: 'Single-line fields', group: 'Editable', size: .new(640, 290))
Widget editFields() => const CoreExample(child: EditFieldsExample());

/// Filter digits, limit input and mask a sample password.
class const EditFieldsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final hidden = useState(true);

    return SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          // #region usage
          const Editable(maxLine: 1, placeholder: 'Enter a title'),
          // #endregion usage
          // #region digits
          Editable(
            maxLine: 1,
            initialText: '25',
            trailingText: ' min',
            inputRules: (
              maxLength: 3,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            style: .new(
              padding: const .all(12),
              borderRadius: .circular(8),
              bgColor: const .new(0xffe5f6f1),
              color: const .new(0xff075b50),
            ),
            caretStyle: const .new(color: .new(0xff087565), width: 2),
          ),
          // #endregion digits
          // #region mask
          Editable(
            maxLine: 1,
            initialText: 'demo123',
            obscuringCharacter: hidden.value ? '•' : null,
            style: .new(
              padding: const .all(12),
              borderRadius: .circular(8),
              bgColor: const .new(0xffedf1ff),
              color: const .new(0xff314372),
            ),
            contentBuilder: (_, body) => Row(
              children: [
                Expanded(child: body),
                Button(
                  onTap: (_) => hidden.value = !hidden.value,
                  child: hidden.value ? 'Show' : 'Hide',
                ),
              ],
            ),
          ),
          // #endregion mask
          const Div(
            style: .new(fontSize: 12, opacity: .7),
            child: 'Use sample text only',
          ),
        ],
      ),
    );
  }
}
