import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;
import 'package:ios_ui/ios_ui.dart';

/// Pin a menu to a button and present filters in a separate popover.
@Preview(name: 'Library menus', group: 'iOS', size: .new(402, 472))
Widget iosMenu() => const IosApp(initialRoute: '/', home: _Library());

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosMenu()));
}

class _Library extends HookWidget {
  const _Library();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final sort = useState('Recent');
    final onlyFavorites = useState(false);
    final popup = useMemoized(GlobalKey<PopupState>.new);
    const library = {'Ocean': true, 'Alpine': false, 'Seoul': true};
    final visible = library.keys
        .where((name) => !onlyFavorites.value || library[name]!)
        .toList();
    if (sort.value == 'Name') visible.sort();
    final menu = IosMenuButton(
      items: [
        const .group(title: 'Sort by'),
        for (final order in ['Recent', 'Name'])
          .new(
            title: order,
            selected: order == sort.value,
            onPressed: () => sort.value = order,
          ),
        const .divider(),
        .new(
          title: 'Reset',
          disabled: sort.value == 'Recent' && !onlyFavorites.value,
          onPressed: () {
            sort.value = 'Recent';
            onlyFavorites.value = false;
          },
        ),
      ],
      child: 'Sort',
    );
    final filter = IosPopover(
      width: 240,
      popupKey: popup,
      triggers: const {},
      builder: (context, close) => Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          const Div(
            style: .new(fontSize: 18, fontWeight: .w600),
            child: 'Show',
          ),
          for (final favorite in [false, true])
            Button(
              style: const .new(padding: .symmetric(horizontal: 6)),
              onTap: (_) {
                onlyFavorites.value = favorite;
                close();
              },
              child: favorite ? 'Favorites' : 'All',
            ),
        ],
      ),
      child: Tooltip(
        message: 'Choose visible albums',
        child: Button(
          onTap: (_) => popup.currentState?.toggle(),
          child: 'Filter',
        ),
      ),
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
              padding: .symmetric(horizontal: 20),
              fontSize: 30,
              fontWeight: .w700,
            ),
            child: 'Albums',
          ),
          Padding(
            padding: const .symmetric(horizontal: 16),
            child: Wrap(
              alignment: .spaceBetween,
              runSpacing: 8,
              children: [menu, filter],
            ),
          ),
          IosListSection.insetGrouped(
            header: '${sort.value} · ${visible.length}',
            children: [
              for (final name in visible)
                ListTile(
                  title: name,
                  leading: Div(
                    style: .new(
                      width: 32,
                      height: 32,
                      borderRadius: .circular(8),
                      bgColor: switch (name) {
                        'Ocean' => const .new(0xff41aff2),
                        'Alpine' => const .new(0xff38bc8c),
                        _ => const .new(0xffdc758b),
                      },
                    ),
                  ),
                  trailing: library[name]!
                      ? const Div(
                          semantics: .new(label: 'Favorite'),
                          child: Badge(isDot: true),
                        )
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
