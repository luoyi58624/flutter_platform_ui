import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, SelectionArea, Scroll, SelectionController, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookBuilder, HookWidget, useEffect, useListenableSelector, useMemoized;

import 'start.dart' show CoreExample;

/// Select and copy.
@Preview(name: 'Select and copy', group: 'Selection', size: .new(640, 328))
Widget selectionDocument() => const CoreExample(child: DocumentExample());

/// Keep the selection when tapping the external toolbar.
class const DocumentExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final selection = useMemoized(SelectionController.new);
    useEffect(() => selection.dispose, [selection]);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region toolbar
        Wrap(
          spacing: 18,
          children: [
            Button(onTap: (_) => selection.selectAll(), child: 'All'),
            Button(onTap: (_) => selection.copy(), child: 'Copy'),
            Button(onTap: (_) => selection.clear(), child: 'Clear'),
          ],
        ),
        // #endregion toolbar
        SizedBox(
          height: 162,
          // #region usage
          child: SelectionArea(
            controller: selection,
            clearOnTapOutside: false,
            child: Scroll(
              children: [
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
          // #endregion usage
        ),
        // #region selected
        HookBuilder(
          builder: (_) {
            final text = useListenableSelector(selection, () => selection.text);
            return Div(
              style: const .new(maxLines: 1, textOverflow: .ellipsis),
              child: text?.replaceAll('\n', ' / ') ?? 'No selection',
            );
          },
        ),
        // #endregion selected
      ],
    );
  }
}
