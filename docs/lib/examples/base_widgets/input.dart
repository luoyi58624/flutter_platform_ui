import 'package:core_widgets/base_widgets.dart' show Input;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Bind a plain input and echo its value.
@Preview(
  name: 'Bind a plain input and echo its value',
  group: 'Base widgets',
  size: .new(640, 168),
)
Widget baseInput() => const CoreExample(child: BaseInputExample());

/// Bind a plain input and echo its value.
class const BaseInputExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final name = useState('');

    return SizedBox(
      width: 260,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Input(placeholder: 'Your name', onChanged: (v) => name.value = v),
          Div(
            child: name.value.isEmpty ? 'Start typing' : 'Hello, ${name.value}',
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
