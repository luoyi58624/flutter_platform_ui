import 'package:core_widgets/cores.dart' show Icon;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Compare pull to refresh in a core scroll view and a Flutter sliver viewport.
@Preview(name: 'Large titles and refresh', group: 'iOS', size: .new(396, 514))
Widget iosScrollView() => const IosApp(
  initialRoute: '/',
  home: Scaffold(body: _Inbox()),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosScrollView()));
}

class _Inbox extends HookWidget {
  const _Inbox();

  @override
  Widget build(BuildContext context) {
    final layout = useState<int?>(0);
    final count = useState(0);
    final add = Button(
      semanticLabel: 'New ticket',
      style: const .new(width: 44, height: 44, padding: .zero, iconSize: 22),
      onTap: (_) => count.value++,
      child: const Icon.svg(
        '<svg viewBox="0 0 24 24"><path d="M4 12h16M12 4v16" stroke="currentColor" '
        'stroke-linecap="round" stroke-width="2"/></svg>',
      ),
    );
    final messages = IosListSection.insetGrouped(
      header: 'Updates: ${count.value}',
      children: [
        for (var i = 0; i < 18; i++)
          ListTile(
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
        ? IosScrollView(
            largeTitle: 'Inbox',
            trailing: add,
            onRefresh: refresh,
            children: [messages],
          )
        : IosSliverScrollView(
            slivers: [
              IosSliverRefreshControl(
                onRefresh: refresh,
                semanticLabel: 'Refreshing',
              ),
              IosSliverNavigationBar(
                largeTitle: 'Inbox',
                trailing: add,
                ignoreStatusBar: true,
              ),
              SliverToBoxAdapter(child: messages),
            ],
          );
    // #endregion usage

    return Column(
      children: [
        Padding(
          padding: const .all(12),
          child: ButtonGroup<int?>.single(
            block: true,
            mandatory: true,
            modelValue: layout,
            children: const [
              .new(value: 0, label: 'Scroll'),
              .new(value: 1, label: 'Sliver'),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}
