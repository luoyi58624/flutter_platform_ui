import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

/// First Material button.
@Preview(
  name: 'First Material button',
  group: 'Material 2',
  size: .new(640, 184),
)
Widget m2Start() => const AndroidStartExample();

// #region setup
void main() => runApp(const AndroidStartExample());

/// Install the preset above routes and overlays.
class AndroidStartExample extends StatelessWidget {
  const AndroidStartExample({super.key, this.child = const _Counter()});

  /// Replace this child to run a different example.
  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: const .new(0xff6200ee),
    initialRoute: '/',
    supportedLocales: const [.new('en', 'US')],
    localizationsDelegates: AndroidComponents.localizationsDelegates,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    builder: (context, navigator) {
      final dark = ThemeModeProvider.isDark(context);
      return ComponentProvider(
        components: const AndroidComponents(),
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

    return AndroidButton(
      type: .primary,
      onTap: (_) => count.value++,
      child: 'Clicks: ${count.value}',
    );
    // #endregion usage
  }
}
