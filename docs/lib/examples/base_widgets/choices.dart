import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, Tag;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Radio, checkbox and toggle tag.
class const BaseChoicesExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final tagged = useState(false);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        Radio(
          builder: (context) => Div(
            child: Div.of(context).isSelected ? '(o) Express' : '( ) Express',
          ),
        ),
        Checkbox(
          builder: (_, checked) =>
              Div(child: checked == true ? '[x] Gift' : '[ ] Gift'),
        ),
        Tag.toggle(
          label: tagged.value ? 'Priority: on' : 'Priority: off',
          onChanged: (v) => tagged.value = v,
        ),
      ],
    );
    // #endregion usage
  }
}
