import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Expand or collapse the project tree.
class M2TreeExample extends StatefulWidget {
  const M2TreeExample({super.key});

  @override
  State<M2TreeExample> createState() => _M2TreeExampleState();
}

class _M2TreeExampleState extends State<M2TreeExample> {
  final project = TreeController(
    expandedKeys: const ['lib'],
    items: const [
      .new(
        value: 'lib',
        label: 'lib',
        children: [
          .new(value: 'main.dart', label: 'main.dart'),
          .new(value: 'app.dart', label: 'app.dart'),
        ],
      ),
      .new(
        value: 'test',
        label: 'test',
        children: [.new(value: 'app_test.dart', label: 'app_test.dart')],
      ),
    ],
  );

  @override
  void dispose() {
    project.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    children: [
      Wrap(
        children: [
          M2Button(
            variant: .text,
            child: 'Expand',
            onTap: (_) => project.expandAll(),
          ),
          M2Button(
            variant: .text,
            child: 'Collapse',
            onTap: (_) => project.collapseAll(),
          ),
        ],
      ),
      Flexible(child: M2Tree(controller: project)),
    ],
  );
}
