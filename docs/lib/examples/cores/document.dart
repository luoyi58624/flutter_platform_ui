import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, DocsSelection, Scroll, SelectionController, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';

/// Keep the selection when tapping the external toolbar.
class const DocumentExample({super.key}) extends StatefulWidget {
  @override
  State<DocumentExample> createState() => _DocumentState();
}

class _DocumentState extends State<DocumentExample> {
  final selection = SelectionController();

  @override
  void dispose() {
    selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Wrap(
        spacing: 18,
        children: [
          Button(onTap: (_) => selection.selectAll(), child: 'All'),
          Button(onTap: (_) => selection.copy(), child: 'Copy'),
          Button(onTap: (_) => selection.clear(), child: 'Clear'),
        ],
      ),
      SizedBox(
        height: 162,
        child: DocsSelection(
          controller: selection,
          clearOnTapOutside: false,
          child: Scroll.virtual(
            segments: [
              VirtualList.builder(
                itemCount: 120,
                itemBuilder: (_, index) => Div(
                  style: const .new(padding: .all(8)),
                  child: '${index + 1}. Walk by the river.',
                ),
              ),
            ],
          ),
        ),
      ),
      ListenableBuilder(
        listenable: selection,
        builder: (_, _) => Div(
          style: const .new(maxLines: 1, textOverflow: .ellipsis),
          child: selection.text?.replaceAll('\n', ' / ') ?? 'No selection',
        ),
      ),
    ],
  );
}
