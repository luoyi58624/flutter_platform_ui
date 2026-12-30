import 'package:core_widgets/cores.dart' show Icon;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter/widgets.dart' show CustomScrollView;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useScrollController, useState;
import 'package:ios_ui/ios_ui.dart';

/// Compare pull to refresh in a core scroll view and a Flutter sliver viewport.
@Preview(name: 'Large titles and refresh', group: 'iOS', size: .new(396, 514))
Widget iosScrollView() => const CupertinoApp(
  initialRoute: '/',
  version: .ios26,
  home: CupertinoPageScaffold(child: _Inbox()),
);

void main() => runApp(iosScrollView());

class _Inbox extends HookWidget {
  const _Inbox();

  @override
  Widget build(BuildContext context) {
    final layout = useState<int?>(0);
    final count = useState(0);
    final controller = useScrollController();
    final add = CupertinoButton(
      semanticLabel: 'New ticket',
      style: const .new(width: 44, height: 44, padding: .zero, iconSize: 22),
      onTap: (_) => count.value++,
      child: const Icon.svg(
        '<svg viewBox="0 0 24 24"><path d="M4 12h16M12 4v16" stroke="currentColor" '
        'stroke-linecap="round" stroke-width="2"/></svg>',
      ),
    );
    final messages = CupertinoListSection.insetGrouped(
      header: 'Updates: ${count.value}',
      children: [
        for (var i = 0; i < 18; i++)
          CupertinoListTile(
            title: 'Ticket ${100 + count.value - i}',
            subtitle: 'Travel desk',
          ),
      ],
    );

    // #region usage
    Future<void> refresh() async {
      await Future<void>.delayed(const .new(milliseconds: 550));
      if (context.mounted) count.value++;
    }

    final body = layout.value == 0
        ? CupertinoScrollView(
            largeTitle: 'Inbox',
            trailing: add,
            onRefresh: refresh,
            children: [messages],
          )
        : CupertinoScrollbar(
            controller: controller,
            child: CustomScrollView(
              controller: controller,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                CupertinoSliverRefreshControl(
                  onRefresh: refresh,
                  semanticLabel: 'Refreshing',
                ),
                CupertinoSliverNavigationBar(
                  largeTitle: 'Inbox',
                  trailing: add,
                  ignoreStatusBar: true,
                ),
                SliverToBoxAdapter(child: messages),
              ],
            ),
          );
    // #endregion usage

    return Column(
      children: [
        Padding(
          padding: const .all(12),
          child: CupertinoSegmentedControl<int>(
            modelValue: layout,
            items: const [
              .new(value: 0, child: 'Scroll'),
              .new(value: 1, child: 'Sliver'),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}
