import 'package:benchmarks/particles.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'example_page.dart';

/// 在示例应用里保留粒子压测的导航与切换入口。
class DivParticlesPage extends StatelessWidget {
  const DivParticlesPage({super.key});

  @override
  Widget build(BuildContext context) => const ParticleBenchmark.page(wrap: _wrap);

  static Widget _wrap(Widget modes, Widget body) => ExamplePage(title: '粒子压测', trailing: modes, child: body);
}
