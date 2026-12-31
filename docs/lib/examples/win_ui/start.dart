import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// First Windows button.
@Preview(name: 'First Windows button', group: 'Windows', size: .new(640, 184))
Widget winStart() => const WinStartExample();

// #region setup
void main() {
  Components.instance = const WinComponents(labels: .english);
  runApp(const App(child: WinStartExample()));
}

/// Install the preset above routes and overlays.
class WinStartExample extends StatelessWidget {
  const WinStartExample({
    super.key,
    this.components = const .new(labels: .english),
    this.child = const _Counter(),
  });

  /// Preview the palette above the navigator without replacing the application.
  final WinComponents components;

  /// Replace this child to run a different example.
  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: const .new(0xff0078d4),
    initialRoute: '/',
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    builder: (context, navigator) {
      final dark = ThemeModeProvider.isDark(context);
      return Div(
        style: components.style,
        child: Div(
          style: .new(
            bgColor: .new(dark ? 0xff202124 : 0xffffffff),
            color: .new(dark ? 0xffffffff : 0xff202124),
            fontSize: 14,
          ),
          child: navigator!,
        ),
      );
    },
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

    return Button(
      type: .primary,
      onTap: (_) => count.value++,
      child: 'Clicks: ${count.value}',
    );
    // #endregion usage
  }
}
