import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// First Material button.
@Preview(
  name: 'First Material button',
  group: 'Material 2',
  size: .new(640, 184),
)
Widget m2Start() => const M2StartExample();

// #region setup
void main() => runApp(const M2StartExample());

/// Install the preset above routes and overlays.
class M2StartExample extends StatelessWidget {
  const M2StartExample({super.key, this.child = const _Counter()});

  /// Replace this child to run a different example.
  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: const .new(0xff6200ee),
    initialRoute: '/',
    supportedLocales: const [.new('en', 'US')],
    localizationsDelegates: M2Components.localizationsDelegates,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    builder: (context, navigator) {
      final dark = ThemeModeProvider.isDark(context);
      return ComponentProvider(
        components: const M2Components(),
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

    return M2Button(
      type: .primary,
      onTap: (_) => count.value++,
      child: 'Clicks: ${count.value}',
    );
    // #endregion usage
  }
}
