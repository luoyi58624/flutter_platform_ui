import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Swipe a message, slide across the actions and expand a folder.
@Preview(name: 'Inbox actions', group: 'iOS', size: .new(402, 530))
Widget iosSwipeActions() => const IosApp(initialRoute: '/', home: _Inbox());

void main() {
  Components.instance = const IosComponents(version: .ios26);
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
      return IosSwipeActions(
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
            color: IosColors.systemOrange.resolveFrom(context),
            onPressed: () => toggle(flagged, name),
          ),
        ],
        child: ListTile(
          title: Div(
            style: .new(fontWeight: seen ? .w400 : .w600),
            child: name,
          ),
          subtitle: notes[name],
          leading: SizedBox(
            width: 8,
            child: Div(
              semantics: seen ? null : const .new(label: 'Unread'),
              child: Badge(
                isDot: true,
                hidden: seen,
                bgColor: IosColors.systemBlue.resolveFrom(context),
              ),
            ),
          ),
          trailing: flag ? const Badge(value: 'Flag') : const SizedBox.shrink(),

          onTap: (_) => toggle(read, name),
        ),
      );
    }

    final active = notes.keys.where((name) => !archive.value.contains(name));
    final unread = active.where((name) => !read.value.contains(name)).length;
    final messages = IosListSection.insetGrouped(
      children: [
        IosExpansionTile(
          title: Row(
            spacing: 6,
            children: [
              const Expanded(child: Div(child: 'Inbox')),
              Badge(value: unread),
            ],
          ),
          initiallyExpanded: true,
          children: [
            for (final name in active) ...[
              const Padding(
                padding: EdgeInsetsDirectional.only(start: 34),
                child: Divider(),
              ),
              message(name),
            ],
            if (active.isEmpty) const ListTile(title: 'All done'),
          ],
        ),
      ],
    );
    // #endregion usage

    return Scaffold(
      style: .new(
        bgColor: IosColors.secondarySystemBackground.resolveFrom(context),
      ),
      body: Scroll(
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
          IosListSection.insetGrouped(
            footer: 'Swipe to read, flag or archive. Tap Inbox to collapse.',
            children: [
              ListTile(
                title: Row(
                  mainAxisAlignment: .spaceBetween,
                  spacing: 6,
                  children: [
                    Expanded(child: Div(child: 'Archive')),
                    Flexible(
                      child: Div(
                        style: const .new(
                          maxLines: 1,
                          textOverflow: .ellipsis,
                          fontSize: 16,
                        ),
                        child: '${archive.value.length}',
                      ),
                    ),
                  ],
                ),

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
