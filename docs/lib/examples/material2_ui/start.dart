import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

void main() => runApp(const M2StartExample());

/// 把预设放在导航器上方，让页面和弹层使用同一套组件样式。
class M2StartExample extends StatelessWidget {
  const M2StartExample({super.key, this.child = const _Counter()});

  /// 换成其他示例组件，即可在同一环境下运行。
  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: const .new(0xff6200ee),
    initialRoute: '/',
    supportedLocales: const [.new('zh', 'CN')],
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
    child: '已点击 $count 次',
  );
}
