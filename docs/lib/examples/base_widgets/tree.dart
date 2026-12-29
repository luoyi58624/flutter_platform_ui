import 'package:core_widgets/base_widgets.dart' show Tree, TreeController;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Expand branches with plain tree rows.
class const BaseTreeExample({super.key}) extends StatefulWidget {
  @override
  State<BaseTreeExample> createState() => _BaseTreeExampleState();
}

class _BaseTreeExampleState extends State<BaseTreeExample> {
  final tree = TreeController(
    items: const [
      .new(
        value: 'src',
        children: [
          .new(value: 'main.dart'),
          .new(value: 'theme.dart'),
        ],
      ),
      .new(value: 'README.md'),
    ],
  );
  @override
  void dispose() {
    tree.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Tree(
    controller: tree,
    expandOnTap: true,
    style: const .new(height: 160),
    builder: (_, item) => Div(child: item.value),
  );
}
