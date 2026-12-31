import 'package:core_widgets/cores.dart' show Div, Icon;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Archive a conversation and restore it from the banner or the empty state.
@Preview(name: 'Banners and empty states', group: 'iOS', size: .new(402, 476))
Widget iosFeedback() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(child: _Messages()),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosFeedback()));
}

class _Messages extends HookWidget {
  const _Messages();

  static const envelope = Icon.svg(
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8">'
    '<rect x="2" y="5" width="20" height="14" rx="3"/>'
    '<path d="m3 7 9 6 9-6"/></svg>',
  );

  @override
  Widget build(BuildContext context) {
    // #region usage
    final empty = useState(false);
    final current = useState<NoticeController?>(null);
    void restore() {
      if (!context.mounted) return;
      current.value?.close();
      empty.value = false;
      CupertinoToast.show(context, message: 'Restored');
    }

    void archive() {
      empty.value = true;
      current.value = CupertinoBanner.show(
        context,
        title: 'Archived',
        message: 'Moved to Archive.',
        leading: envelope,
        actionLabel: 'Undo',
        onAction: restore,
        dismissLabel: 'Dismiss',
      );
    }

    if (empty.value) {
      return CupertinoContentUnavailableView(
        title: 'No messages',
        description: 'Your inbox is clear.',
        image: envelope,
        actions: [Button(onTap: (_) => restore(), child: 'Restore')],
      );
    }
    // #endregion usage

    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 20,
        children: [
          const Div(
            style: .new(fontSize: 21, iconSize: 24, fontWeight: .w600),
            child: CupertinoLabel(title: 'Inbox', icon: envelope),
          ),
          const CupertinoListSection.insetGrouped(
            children: [
              CupertinoListTile(title: 'Nora', subtitle: 'New sketches'),
            ],
          ),
          Button(variant: .flat, onTap: (_) => archive(), child: 'Archive'),
        ],
      ),
    );
  }
}
