import 'package:benchmarks/particles.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

/// Compare per-particle renderers with shared motion.
@Preview(name: 'Particle rendering', group: 'Div', size: .new(640, 500))
Widget divParticles() => const ParticlesExample();

/// The docs preview uses the standalone benchmark without its navigation bar.
class ParticlesExample extends StatelessWidget {
  const ParticlesExample({super.key});

  @override
  Widget build(BuildContext context) => const ParticleBenchmark();
}
