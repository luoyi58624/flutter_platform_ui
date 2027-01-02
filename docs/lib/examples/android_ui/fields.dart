import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useValueNotifier;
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
class const AndroidFieldsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 320,
    child: Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        const Input(
          themeData: AndroidInputThemeData(prefix: Icons.mail, clearable: true),
          placeholder: 'Email',
        ),
        // #endregion usage
        // #region password
        Input(
          modelValue: useValueNotifier('test123'),
          obscureText: true,
          themeData: const AndroidInputThemeData(
            showPassword: true,
            prefix: Icons.lock,
          ),
        ),
        // #endregion password
        // #region textarea
        const Input.textarea(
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
