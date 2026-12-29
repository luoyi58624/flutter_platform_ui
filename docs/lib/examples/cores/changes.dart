import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, VirtualListController;
import 'package:core_widgets/flutter_widgets.dart';

/// Keep a visible note in place when the list changes above it.
class const ScrollChangesExample({super.key}) extends StatefulWidget {
  @override
  State<ScrollChangesExample> createState() => _ScrollChangesState();
}

class _ScrollChangesState extends State<ScrollChangesExample> {
  final rows = VirtualListController();
  final notes = List.generate(60, (i) => 60 - i);
  int last = 60;

  void insert() => setState(() {
    notes.insert(0, ++last);
    rows.notifyItemsInserted(0, 1);
  });

  void remove() => setState(() {
    notes.removeAt(0);
    rows.notifyItemsRemoved(0, 1);
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          Button(onTap: (_) => insert(), child: 'Insert'),
          Button(
            disabled: notes.length <= 1,
            onTap: (_) => remove(),
            child: 'Drop',
          ),
          Button(onTap: (_) => rows.jumpToIndex(0), child: 'Top'),
        ],
      ),
      Div(child: '${notes.length} notes'),
      SizedBox(
        height: 180,
        child: Scroll.virtual(
          segments: [
            VirtualList.builder(
              controller: rows,
              itemCount: notes.length,
              itemBuilder: (_, i) => Div(
                key: ValueKey(notes[i]),
                style: .new(
                  height: notes[i].isEven ? 36 : 44,
                  alignment: .center,
                  bgColor: .new(notes[i].isEven ? 0xffeef6f4 : 0xffdbefea),
                  color: const .new(0xff075b50),
                ),
                child: 'Note ${notes[i]}',
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
