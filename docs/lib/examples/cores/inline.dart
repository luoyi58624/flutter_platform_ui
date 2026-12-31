import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import 'start.dart' show CoreExample;

/// Inline tags.
@Preview(name: 'Inline tags', group: 'Editable', size: .new(640, 226))
Widget editInline() => const CoreExample(child: InlineExample());

/// Inline widgets preserve the original text for copying.
class const InlineExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<EditableState>.new);
    final render = useState(true);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        Editable(
          key: editor,
          initialText: '@Mia to review, @Wei to publish.',
          minLine: 2,
          maxLine: 3,
          style: const .new(padding: .all(10), lineHeight: 1.8),
          inlineRules: render.value
              ? {RegExp(r'@[a-zA-Z]+'): (_, match) => Mention(name: match[0]!)}
              : null,
        ),
        Wrap(
          spacing: 24,
          children: [
            Button(
              onTap: (_) => editor.currentState!.insertText(' @Lin '),
              child: 'Add @Lin',
            ),
            Button(
              onTap: (_) => render.value = !render.value,
              child: render.value ? 'Source' : 'Show tags',
            ),
          ],
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Decorate a matched name without changing its source text.
class const Mention({super.key, required final String name})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      padding: const .symmetric(horizontal: 5),
      borderRadius: .circular(5),
      bgColor: const .new(0xffe9e4ff),
      color: const .new(0xff5438a0),
    ),
    child: name,
  );
}
// #endregion implementation
