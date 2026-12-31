import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Swipe a message, slide across the actions and expand a folder.
@Preview(name: 'Inbox actions', group: 'iOS', size: .new(402, 530))
Widget iosSwipeActions() =>
    const CupertinoApp(initialRoute: '/', home: _Inbox());

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosSwipeActions()));
}

class _Inbox extends HookWidget {
  const _Inbox();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final archive = useState(<String>[]);
    final read = useState(<String>{});
    final flagged = useState(<String>{});
    const notes = {
      'Nora': 'Field notes',
      'Leo': 'New sketches',
      'Maya': 'Weekend plans',
    };

    void toggle(ValueNotifier<Set<String>> model, String name) {
      final next = {...model.value};
      if (!next.add(name)) next.remove(name);
      model.value = next;
    }

    Widget message(String name) {
      final seen = read.value.contains(name);
      final flag = flagged.value.contains(name);
      return CupertinoSwipeActions(
        key: ValueKey(name),
        allowsFullSwipe: true,
        leading: [
          .new(
            label: seen ? 'Unread' : 'Read',
            onPressed: () => toggle(read, name),
          ),
        ],
        trailing: [
          .new(
            label: 'Archive',
            color: const .new(0xff6254cf),
            onPressed: () => archive.value = [...archive.value, name],
          ),
          .new(
            label: flag ? 'Unflag' : 'Flag',
            color: CupertinoColors.systemOrange.resolveFrom(context),
            onPressed: () => toggle(flagged, name),
          ),
        ],
        child: CupertinoListTile(
          title: Div(
            style: .new(fontWeight: seen ? .w400 : .w600),
            child: name,
          ),
          subtitle: notes[name],
          leading: SizedBox(
            width: 8,
            child: CupertinoBadge.dot(
              hidden: seen,
              color: CupertinoColors.systemBlue.resolveFrom(context),
              semanticLabel: 'Unread',
            ),
          ),
          trailing: flag ? const CupertinoBadge(value: 'Flag') : null,
          showChevron: false,
          onTap: (_) => toggle(read, name),
        ),
      );
    }

    final active = notes.keys.where((name) => !archive.value.contains(name));
    final unread = active.where((name) => !read.value.contains(name)).length;
    final messages = CupertinoListSection.insetGrouped(
      children: [
        CupertinoExpansionTile(
          title: 'Inbox',
          initiallyExpanded: true,
          additionalInfo: CupertinoBadge(value: unread),
          children: [
            for (final name in active) ...[
              const CupertinoDivider(indent: 34),
              message(name),
            ],
            if (active.isEmpty) const CupertinoListTile(title: 'All done'),
          ],
        ),
      ],
    );
    // #endregion usage

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.secondarySystemBackground.resolveFrom(
        context,
      ),
      child: Scroll(
        padding: const .symmetric(vertical: 20),
        spacing: 16,
        children: [
          const Div(
            style: .new(
              padding: .symmetric(horizontal: 22),
              fontSize: 32,
              fontWeight: .w700,
            ),
            child: 'Mail',
          ),
          messages,
          CupertinoListSection.insetGrouped(
            footer: 'Swipe to read, flag or archive. Tap Inbox to collapse.',
            children: [
              CupertinoListTile(
                title: 'Archive',
                additionalInfo: '${archive.value.length}',
                trailing: archive.value.isEmpty
                    ? null
                    : Button(
                        onTap: (_) => archive.value = archive.value.sublist(
                          0,
                          archive.value.length - 1,
                        ),
                        child: 'Undo',
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
