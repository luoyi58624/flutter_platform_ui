import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'example_page.dart';

/// 复选框单独使用、分组多选与半选联动。
class CheckboxPage extends StatefulWidget {
  const CheckboxPage({super.key});

  @override
  State<CheckboxPage> createState() => _CheckboxPageState();
}

class _CheckboxPageState extends State<CheckboxPage> {
  final _selected = ValueNotifier<List<String>>(['文档']);

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  static const _items = ['文档', '照片', '视频'];

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '复选框',
    child: Scroll(
      children: [
        Padding(
          padding: const .all(24),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 12,
            children: [
              const Text('独立使用', style: .new(fontWeight: .w600)),
              const Checkbox.toggle(label: '自动保存'),
              const Divider(),
              const Text('分组多选 · 同步内容', style: .new(fontWeight: .w600)),
              CheckboxGroup<String>(
                modelValue: _selected,
                child: Wrap(
                  spacing: 20,
                  children: [
                    const Checkbox.indeterminate(_items, label: '全选'),
                    for (final item in _items) Checkbox(value: item, label: item),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
