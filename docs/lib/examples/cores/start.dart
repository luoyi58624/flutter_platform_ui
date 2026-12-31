import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// First Div.
@Preview(name: 'First Div', group: 'Core', size: .new(640, 160))
Widget coreStart() => const CoreExample();

// #region setup
void main() {
  Components.instance = const Components();
  runApp(const App(child: CoreExample()));
}

/// Put the shared defaults above the navigator and its overlays.
class CoreExample extends StatelessWidget {
  const CoreExample({super.key, this.child = const _Counter()});

  /// Replace the child to try a different example.
  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const .new(0xff087565),
    debugShowCheckedModeBanner: false,
    initialRoute: '/',
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    builder: (_, navigator) =>
        Div(style: const .new(fontSize: 15), child: navigator!),
    home: Center(child: child),
  );
}
// #endregion setup

class _Counter extends HookWidget {
  const _Counter();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final count = useState(0);

    return Div(
      style: .new(
        padding: const .symmetric(horizontal: 20, vertical: 12),
        borderRadius: .circular(8),
        bgColor: const .new(0xff087565),
        color: const .new(0xffffffff),
        onTap: const .new(opacity: .7),
      ),
      event: .new(onTap: (_) => count.value++),
      child: 'Clicks: ${count.value}',
    );
    // #endregion usage
  }
}
