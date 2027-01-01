import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Prefixes, password visibility and text limits.
@Preview(
  name: 'Prefixes, password visibility and text limits',
  group: 'Material 2',
  size: .new(640, 380),
)
Widget m2Fields() => const AndroidStartExample(child: AndroidFieldsExample());

/// Prefixes, password visibility and text limits.
class const AndroidFieldsExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 320,
    child: Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        Input(
          themeData: AndroidInputThemeData(
            prefixIcon: Icons.mail,
            clearable: true,
          ),
          placeholder: 'Email',
        ),
        // #endregion usage
        // #region password
        Input(
          value: 'test123',
          obscureText: true,
          themeData: AndroidInputThemeData(
            showPassword: true,
            prefixIcon: Icons.lock,
          ),
        ),
        // #endregion password
        // #region textarea
        Input.textarea(
          placeholder: 'Short bio',
          minLine: 2,
          maxLine: 4,
          maxLength: 60,
          themeData: AndroidInputThemeData(showWordLimit: true),
        ),
        // #endregion textarea
      ],
    ),
  );
}
