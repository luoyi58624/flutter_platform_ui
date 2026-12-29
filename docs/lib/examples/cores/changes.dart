import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, VirtualListController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useRef, useState;

/// Keep a visible note in place when the list changes above it.
class const ScrollChangesExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final rows = useMemoized(VirtualListController.new);
    final initial = useMemoized(() => List.generate(60, (i) => 60 - i));
    final notes = useState(initial);
    final last = useRef(60);

    void insert() {
      notes.value = [++last.value, ...notes.value];
      rows.notifyItemsInserted(0, 1);
    }

    void remove() {
      notes.value = notes.value.sublist(1);
      rows.notifyItemsRemoved(0, 1);
    }

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            Button(onTap: (_) => insert(), child: 'Insert'),
            Button(
              disabled: notes.value.length <= 1,
              onTap: (_) => remove(),
              child: 'Drop',
            ),
            Button(onTap: (_) => rows.jumpToIndex(0), child: 'Top'),
          ],
        ),
        Div(child: '${notes.value.length} notes'),
        SizedBox(
          height: 180,
          child: Scroll.virtual(
            segments: [
              VirtualList.builder(
                controller: rows,
                itemCount: notes.value.length,
                itemBuilder: (_, i) => Div(
                  key: ValueKey(notes.value[i]),
                  style: .new(
                    height: notes.value[i].isEven ? 36 : 44,
                    alignment: .center,
                    bgColor: .new(
                      notes.value[i].isEven ? 0xffeef6f4 : 0xffdbefea,
                    ),
                    color: const .new(0xff075b50),
                  ),
                  child: 'Note ${notes.value[i]}',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
