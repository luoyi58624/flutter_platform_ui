import 'package:core_widgets/base_widgets.dart' show Scaffold;
import 'package:core_widgets/cores.dart' show Div, Icon, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Switch tabs and return from a detail route.
@Preview(name: 'Navigation and tabs', group: 'iOS', size: .new(640, 374))
Widget iosNavigation() => const _NavigationExample();

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosNavigation()));
}

class _NavigationExample extends HookWidget {
  const _NavigationExample();

  @override
  Widget build(BuildContext context) {
    final version = useState<IosVersion?>(.ios26);
    return IosStartExample(
      version: version.value ?? .ios18,
      fill: true,
      child: _Trips(version: version),
    );
  }
}

class _Trips extends HookWidget {
  const _Trips({required this.version});

  final ValueNotifier<IosVersion?> version;

  @override
  Widget build(BuildContext context) {
    // #region usage
    final index = useState(0);
    final place = index.value == 0 ? 'Kyoto' : 'Osaka';
    return Scaffold(
      appBar: AppBar.buildToolbar(
        title: index.value == 0 ? 'Trips' : 'Saved',
        actions: [
          Button(
            onTap: (_) => Navigator.of(context).push<void>(
              PageRouteBuilder(
                pageBuilder: (_, _, _) => Scaffold(
                  appBar: AppBar.buildToolbar(
                    title: place,
                    style: .new(
                      vars: {
                        Tokens.appBar: IosAppBarThemeData(
                          backButtonLabel: 'Back',
                        ),
                      },
                    ),
                  ),
                  body: Center(child: Div(child: 'A day in $place')),
                ),
              ),
            ),
            child: 'Open',
          ),
        ],
      ),
      body: Center(
        child: SizedBox(
          width: 264,
          child: Scroll.single(
            child: Column(
              mainAxisSize: .min,
              spacing: 18,
              children: [
                Div(
                  style: const .new(fontSize: 28, fontWeight: .w600),
                  child: place,
                ),
                ButtonGroup<IosVersion?>.single(
                  block: true,
                  mandatory: true,
                  modelValue: version,
                  onChanged: (next) {
                    if (next != null) {
                      Components.instance = IosComponents(version: next);
                    }
                  },
                  children: const [
                    .new(value: IosVersion.ios18, label: 'iOS 18'),
                    .new(value: IosVersion.ios26, label: 'iOS 26'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      footer: BottomTabBar(
        selectedIndex: index.value,
        onChanged: (i) => index.value = i,
        children: const [
          .new(icon: _map, label: 'Explore'),
          .new(icon: _heart, selectedIcon: _favorite, label: 'Favorites'),
        ],
      ),
    );
    // #endregion usage
  }

  // #region icons
  static const _map = Icon.svg(
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round">'
    '<path d="m2.5 5.5 6-2.5 7 2.5 6-2.5v15.5l-6 2.5-7-2.5-6 2.5zM8.5 3v15.5m7-13V21"/></svg>',
  );
  static const _shape =
      'M12 21C10 19 2 14 2 8a5.5 5.5 0 0 1 10-3 5.5 5.5 0 0 1 10 3c0 6-8 11-10 13Z';
  static const _heart = Icon.svg(
    '<svg viewBox="0 0 24 24"><path d="$_shape" fill="none" stroke="currentColor" stroke-width="1.8"/></svg>',
  );
  static const _favorite = Icon.svg(
    '<svg viewBox="0 0 24 24"><path d="$_shape" fill="currentColor"/></svg>',
  );
  // #endregion icons
}
