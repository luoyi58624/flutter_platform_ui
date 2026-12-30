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
              _choice('自动保存'),
              const Divider(),
              const Text('分组多选 · 同步内容', style: .new(fontWeight: .w600)),
              CheckboxGroup<String>(
                value: const ['文档'],
                child: Wrap(
                  spacing: 20,
                  children: [_choice('全选', all: true), for (final item in _items) _choice(item)],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// 只有全选项依赖整个分组。普通项只订阅自己的选中状态，组外则独立切换。
  Widget _choice(String label, {bool all = false}) => Builder(
    builder: (context) {
      final group = CheckboxGroup.maybeOf(context, option: all ? null : label);
      final count = group?.modelValue.length ?? 0;
      return Checkbox(
        grouped: group != null,
        value: all ? count == _items.length : group?.hasElement(label),
        indeterminate: all && count > 0 && count < _items.length,
        onChanged: group == null
            ? null
            : all
            ? (checked) => group.modelValue = checked ? _items : <String>[]
            : (_) => group.toggleElement(label),
        style: const .new(
          padding: .symmetric(vertical: 10),
          cursor: SystemMouseCursors.click,
          onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineColor: .new(0xff2861dd))),
        ),
        builder: (context, checked) => _content(label, checked),
      );
    },
  );

  /// 圆角方框用平台图标区分选中和半选，文字与标记共享命中区域。
  Widget _content(String label, bool? checked) {
    final icons = PlatformIcons.current;
    return Row(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        Div(
          style: .new(
            width: 18,
            height: 18,
            alignment: .center,
            borderRadius: .circular(4),
            border: checked == false ? const .all(borderColor: .new(0xff919eb3)) : null,
            bgColor: checked == false ? null : const .new(0xff2861dd),
            iconSize: 14,
            iconColor: const .new(0xffffffff),
          ),
          child: switch (checked) {
            true => icons.check,
            null => icons.remove,
            false => null,
          },
        ),
        Text(label),
      ],
    );
  }
}
