import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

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

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => M2Button(
    type: .primary,
    onTap: (_) => setState(() => count++),
    child: 'Clicks: $count',
  );
}
