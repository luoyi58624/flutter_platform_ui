import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Drag above the tabs and release to change the itinerary.
@Preview(name: 'Slide between tabs', group: 'iOS', size: .new(398, 408))
Widget iosTabs() => const IosApp(
  initialRoute: '/',
  home: IosPageScaffold(
    navigationBar: AppBar.buildToolbar(title: 'Day trips'),
    child: Center(
      child: SizedBox(width: 360, child: Scroll.single(child: _Trips())),
    ),
  ),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosTabs()));
}

class _Trips extends HookWidget {
  const _Trips();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final follow = useState(true);
    return Padding(
      padding: const .symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: .min,
        spacing: 20,
        children: [
          Tabs<int>(
            style: .new(
              vars: {Tokens.tabs: IosTabsThemeData(followFinger: follow.value)},
            ),
            contentStyle: const .new(padding: .only(top: 16)),
            tabs: const [
              .new(value: 1, label: 'Today', child: _Trip('Kyoto')),
              .new(value: 2, label: 'Next', child: _Trip('Osaka')),
            ],
          ),
          const Divider(),
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              const Flexible(child: Div(child: 'Follow')),
              Switch(modelValue: follow, semanticLabel: 'Follow outside'),
            ],
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

class _Trip extends HookWidget {
  const _Trip(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final saved = useState(false);
    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Div(
          style: const .new(fontWeight: .w600, fontSize: 28),
          child: name,
        ),
        Button(
          variant: .flat,
          onTap: (_) => saved.value = !saved.value,
          child: saved.value ? 'Saved' : 'Save',
        ),
      ],
    );
  }
}
