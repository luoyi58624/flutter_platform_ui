import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Prefixes, password visibility and text limits.
@Preview(
  name: 'Prefixes, password visibility and text limits',
  group: 'Material 2',
  size: .new(640, 380),
)
Widget m2Fields() => const M2StartExample(child: M2FieldsExample());

/// Prefixes, password visibility and text limits.
class const M2FieldsExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 320,
    child: Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        M2Input(prefixIcon: Icons.mail, placeholder: 'Email', clearable: true),
        // #endregion usage
        // #region password
        M2Input(
          value: 'test123',
          obscureText: true,
          showPassword: true,
          prefixIcon: Icons.lock,
        ),
        // #endregion password
        // #region textarea
        M2Input.textarea(
          placeholder: 'Short bio',
          autosize: true,
          minLine: 2,
          maxLine: 4,
          maxLength: 60,
          showWordLimit: true,
        ),
        // #endregion textarea
      ],
    ),
  );
}
