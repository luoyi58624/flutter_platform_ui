import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useRef, useState;

/// Keep a visible note in place when the list changes above it.
class const ScrollChangesExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region mutations
    final rows = useMemoized(GlobalKey<ScrollState>.new);
    final initial = useMemoized(() => List.generate(60, (i) => 60 - i));
    final notes = useState(initial);
    final last = useRef(60);

    void insert() {
      notes.value = [++last.value, ...notes.value];
      rows.currentState!.notifyItemsInserted(0, 1);
    }

    void remove() {
      notes.value = notes.value.sublist(1);
      rows.currentState!.notifyItemsRemoved(0, 1);
    }
    // #endregion mutations

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region actions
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
            Button(
              onTap: (_) => rows.currentState!.jumpToIndex(0),
              child: 'Top',
            ),
          ],
        ),
        // #endregion actions
        Div(child: '${notes.value.length} notes'),
        // #region usage
        SizedBox(
          height: 180,
          child: Scroll(
            key: rows,
            children: [
              VirtualList.builder(
                itemCount: notes.value.length,
                itemBuilder: (_, i) =>
                    NoteRow(key: ValueKey(notes.value[i]), id: notes.value[i]),
              ),
            ],
          ),
        ),
        // #endregion usage
      ],
    );
  }
}

// #region implementation
/// Vary the row height by stable ID, not by position.
class const NoteRow({super.key, required final int id})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      height: id.isEven ? 36 : 44,
      alignment: .center,
      bgColor: .new(id.isEven ? 0xffeef6f4 : 0xffdbefea),
      color: const .new(0xff075b50),
    ),
    child: 'Note $id',
  );
}
// #endregion implementation
