import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/flutter_widgets.dart';

/// A button without a skin.
class const BaseButtonExample({super.key}) extends StatefulWidget {
  @override
  State<BaseButtonExample> createState() => _BaseButtonExampleState();
}

class _BaseButtonExampleState extends State<BaseButtonExample> {
  int count = 0;

  @override
  Widget build(BuildContext context) =>
      Button(onTap: (_) => setState(() => count++), child: 'Press me ($count)');
}
