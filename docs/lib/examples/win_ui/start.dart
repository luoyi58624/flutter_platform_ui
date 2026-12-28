import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

void main() => runApp(const WinStartExample());

/// 把预设放在导航器上方，让页面和弹层使用同一套组件样式。
class WinStartExample extends StatelessWidget {
  const WinStartExample({super.key, this.child = const _Counter()});

  /// 换成其他示例组件，即可在同一环境下运行。
  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: const .new(0xff0078d4),
    initialRoute: '/',
    pageRouteBuilder: <T>(settings, builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    builder: (context, navigator) {
      final dark = ThemeModeProvider.isDark(context);
      return ComponentProvider(
        components: const WinComponents(),
        child: Div(
          style: .new(
            bgColor: .new(dark ? 0xff202124 : 0xffffffff),
            color: .new(dark ? 0xffffffff : 0xff202124),
            fontSize: 14,
            fontFamily: 'Segoe UI',
            fontFamilyFallback: WinComponents.fontFallback,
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
  Widget build(BuildContext context) =>
      WinButton(primary: true, onTap: (_) => setState(() => count++), child: '已点击 $count 次');
}
