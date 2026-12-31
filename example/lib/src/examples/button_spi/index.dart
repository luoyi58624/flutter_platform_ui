import 'package:core_widgets/cores.dart' show ComponentProvider, Text;
import 'package:core_widgets/flutter_widgets.dart';

import '../../pages/example_page.dart';
import 'android.dart';
import 'button.dart';
import 'ios.dart';

/// 点按钮模拟换包，观察同一行构造代码返回的真实类型。
class ButtonSpiPage extends StatefulWidget {
  const ButtonSpiPage({super.key});

  @override
  State<ButtonSpiPage> createState() => _ButtonSpiPageState();
}

class _ButtonSpiPageState extends State<ButtonSpiPage> {
  bool _ios = false;

  @override
  Widget build(BuildContext context) => ComponentProvider(
    components: MyComponents(createButton: _ios ? IosButton.new : AndroidButton.new),
    child: Builder(builder: _demo),
  );

  Widget _demo(BuildContext context) {
    final button = Button(context, child: const Text('切换实现'), onPressed: () => setState(() => _ios = !_ios));
    return ExamplePage(
      title: '按钮多态',
      child: Center(
        child: Column(mainAxisSize: .min, spacing: 16, children: [Text('Button → ${button.runtimeType}'), button]),
      ),
    );
  }
}
