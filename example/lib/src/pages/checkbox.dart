import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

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
                child: Builder(
                  builder: (context) {
                    final group = CheckboxGroup.of(context);
                    final count = group.modelValue.length;
                    return Wrap(
                      spacing: 20,
                      children: [
                        _choice(
                          '全选',
                          value: count == _items.length,
                          indeterminate: count > 0 && count < _items.length,
                          onChanged: (all) => group.modelValue = all ? _items : <String>[],
                        ),
                        for (final item in _items)
                          _choice(item, value: group.hasElement(item), onChanged: (_) => group.modelValue = item),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// 圆角方框用平台图标区分选中和半选，文字与标记共享命中区域。
  Widget _choice(String label, {bool? value, bool indeterminate = false, ValueChanged<bool>? onChanged}) => Checkbox(
    value: value,
    indeterminate: indeterminate,
    onChanged: onChanged,
    style: const Style(
      padding: EdgeInsets.symmetric(vertical: 10),
      cursor: SystemMouseCursors.click,
      onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineColor: Color(0xff2861dd))),
    ),
    builder: (context, checked) {
      final icons = PlatformIcons.current;
      return Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          Div(
            style: Style(
              width: 18,
              height: 18,
              alignment: .center,
              borderRadius: .circular(4),
              border: checked == false ? const Border.all(borderColor: Color(0xff919eb3)) : null,
              bgColor: checked == false ? null : const Color(0xff2861dd),
              iconSize: 14,
              iconColor: const Color(0xffffffff),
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
    },
  );
}
