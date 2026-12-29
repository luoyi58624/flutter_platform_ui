import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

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
