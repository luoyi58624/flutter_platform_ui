import 'package:core_widgets/cores.dart' show Div, Icon, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;
import 'package:ios_ui/ios_ui.dart';

/// Each tab keeps its own route history.
@Preview(name: 'Independent tabs', group: 'iOS', size: .new(396, 506))
Widget iosApp() => const _TravelApp();

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosApp()));
}

class _TravelApp extends HookWidget {
  const _TravelApp();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final dark = useState(false);
    final keys = useMemoized(
      () => [for (var i = 0; i < 2; i++) GlobalKey<NavigatorState>()],
    );
    return IosApp(
      initialRoute: '/',
      theme: IosThemeData(
        brightness: dark.value ? .dark : .light,
        primaryColor: const .new(0xff007e77),
      ),
      home: IosTabScaffold(
        items: const [
          .new(icon: _compass, label: 'Explore'),
          .new(icon: _bookmark, label: 'Saved'),
        ],
        onReselect: (i) =>
            keys[i].currentState?.popUntil((route) => route.isFirst),
        tabBuilder: (_, i) => IosTabView(
          navigatorKey: keys[i],
          defaultTitle: i == 0 ? 'Explore' : 'Saved',
          builder: (_) => _Cities(dark: dark, saved: i == 1),
        ),
      ),
    );
    // #endregion usage
  }

  static const _compass = Icon.svg(
    '<svg viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.8" fill="none">'
    '<circle cx="12" cy="12" r="9"/><path d="M16 8l-3 5-5 3 3-5z" stroke-linejoin="round"/></svg>',
  );
  static const _bookmark = Icon.svg(
    '<svg viewBox="0 0 24 24"><path d="M5 4q0-1 1-1h12q1 0 1 1v17l-7-5-7 5z" '
    'stroke="currentColor" fill="none" stroke-width="2" stroke-linejoin="round"/></svg>',
  );
}

class _Cities extends StatelessWidget {
  const _Cities({required this.dark, required this.saved});

  final ValueNotifier<bool> dark;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final cities = saved ? ['Oslo', 'Paris'] : ['Kyoto', 'Lisbon', 'Taipei'];
    return IosPageScaffold(
      navigationBar: const AppBar.buildToolbar(),
      child: Scroll(
        spacing: 16,
        children: [
          IosListSection.insetGrouped(
            header: 'Cities',
            children: [
              for (final city in cities)
                ListTile(
                  title: city,
                  onTap: (_) => Navigator.of(context).push<void>(
                    IosPageRoute(
                      title: city,
                      builder: (_) => IosPageScaffold(
                        navigationBar: const AppBar.buildToolbar(
                          style: .new(
                            vars: {
                              Tokens.appBar: IosAppBarThemeData(
                                backButtonLabel: 'Back',
                              ),
                            },
                          ),
                        ),
                        child: Center(
                          child: Div(
                            style: const .new(fontWeight: .w600, fontSize: 20),
                            child: 'A day in $city',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IosListSection.insetGrouped(
            children: [
              ListTile(
                title: 'Dark',
                trailing: Switch(
                  modelValue: dark,
                  semanticLabel: 'Dark appearance',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
