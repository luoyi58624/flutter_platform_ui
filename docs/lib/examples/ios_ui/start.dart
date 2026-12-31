import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// First iOS button.
@Preview(name: 'First iOS button', group: 'iOS', size: .new(640, 184))
Widget iosStart() => const IosStartExample();

// #region setup
void main() {
  Components.instance = const CupertinoComponents();
  runApp(const App(child: IosStartExample()));
}

/// Install the iOS preset once, above routes and overlays.
class IosStartExample extends StatelessWidget {
  const IosStartExample({
    super.key,
    this.version = .ios18,
    this.fill = false,
    this.child = const _Counter(),
  });

  /// Replace the preset without replacing the navigator.
  final CupertinoVersion version;

  /// A full page owns its viewport. Compact examples scroll only if needed.
  final bool fill;

  /// The example to run inside the app.
  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: const .new(0xff007aff),
    initialRoute: '/',
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    builder: (_, navigator) => Div(
      style: CupertinoComponents(version: version).style,
      child: navigator!,
    ),
    home: fill ? child : Center(child: Scroll.single(child: child)),
  );
}
// #endregion setup

class _Counter extends HookWidget {
  const _Counter();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final count = useState(0);

    return Button(
      variant: .flat,
      onTap: (_) => count.value++,
      child: 'Clicks: ${count.value}',
    );
    // #endregion usage
  }
}
