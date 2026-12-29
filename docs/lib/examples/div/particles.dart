import 'package:benchmarks/particles.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// The docs preview uses the standalone benchmark without its navigation bar.
class ParticlesExample extends StatelessWidget {
  const ParticlesExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    return const ParticleBenchmark();
    // #endregion usage
  }
}
