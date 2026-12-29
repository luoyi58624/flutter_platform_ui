import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';

/// Inline widgets preserve the original text for copying.
class const InlineExample({super.key}) extends StatefulWidget {
  @override
  State<InlineExample> createState() => _InlineState();
}

class _InlineState extends State<InlineExample> {
  final editor = GlobalKey<EditableState>();
  bool render = true;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      Editable(
        key: editor,
        initialText: '@Mia to review, @Wei to publish.',
        minLine: 2,
        maxLine: 3,
        style: const .new(padding: .all(10), lineHeight: 1.8),
        inlineRules: render
            ? {
                RegExp(r'@[a-zA-Z]+'): (_, match) => Div(
                  style: .new(
                    padding: const .symmetric(horizontal: 5),
                    borderRadius: .circular(5),
                    bgColor: const .new(0xffe9e4ff),
                    color: const .new(0xff5438a0),
                  ),
                  child: match[0],
                ),
              }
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
            onTap: (_) => setState(() => render = !render),
            child: render ? 'Source' : 'Show tags',
          ),
        ],
      ),
    ],
  );
}
