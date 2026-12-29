import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Keep the current folder separate from the list's scroll position.
class const WinWorkspaceExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final folder = useState('Drafts');
    final month = useState(1);

    return SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          WinTabs<String>(
            value: folder.value,
            tabs: const [
              .new(value: 'Drafts', label: 'Drafts'),
              .new(value: 'Sent', label: 'Sent'),
            ],
            onChanged: (v) => folder.value = v,
          ),
          WinScrollStrip(
            label: 'Month',
            child: Row(
              mainAxisSize: .min,
              spacing: 6,
              children: [
                for (var m = 1; m <= 12; m++)
                  WinToggleButton(
                    value: month.value == m,
                    onChanged: (_) => month.value = m,
                    child: 'M$m',
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 168,
            child: WinScrollFrame(
              verticalStep: 28,
              fixedTracks: const {.vertical},
              child: Scroll(
                children: [
                  for (var i = 1; i <= 40; i++)
                    Div(
                      style: const .new(height: 28, alignment: .centerLeft),
                      child: '${folder.value} / ${month.value} / $i',
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
