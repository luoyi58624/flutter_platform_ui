import 'package:core_widgets/cores.dart' show ComponentProvider, Div;
import 'package:core_widgets/flutter_widgets.dart';

void main() => runApp(const CoreExample());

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
    builder: (_, navigator) => ComponentProvider(
      components: const .new(),
      style: const .new(fontSize: 15),
      child: navigator!,
    ),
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
  Widget build(BuildContext context) => Div(
    style: .new(
      padding: const .symmetric(horizontal: 20, vertical: 12),
      borderRadius: .circular(8),
      bgColor: const .new(0xff087565),
      color: const .new(0xffffffff),
      onTap: const .new(opacity: .7),
    ),
    event: .new(onTap: (_) => setState(() => count++)),
    child: 'Clicks: $count',
  );
}
