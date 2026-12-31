import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'example_page.dart';

/// 复选框单独使用、分组多选与半选联动。
class CheckboxPage extends StatelessWidget {
  const CheckboxPage({super.key});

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
                value: const ['文档'],
                child: Wrap(
                  spacing: 20,
                  children: [
                    Builder(builder: _selectAll),
                    for (final item in _items) Checkbox(label: item),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// 全选项依赖整组；普通项只订阅各自的选中和可用状态。
  Widget _selectAll(BuildContext context) {
    final group = CheckboxGroup.of(context);
    final count = group.modelValue.length;
    return Checkbox.toggle(
      label: '全选',
      grouped: true,
      value: count == _items.length,
      indeterminate: count > 0 && count < _items.length,
      onChanged: (checked) => group.modelValue = checked ? _items : <String>[],
    );
  }
}
