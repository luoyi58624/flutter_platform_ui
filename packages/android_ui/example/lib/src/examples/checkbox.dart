import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 媒体备份：全选行本身不是一个业务选项，只随可用选项的集合更新。
class CheckboxExample extends StatefulWidget {
  const CheckboxExample({super.key});

  @override
  State<CheckboxExample> createState() => _CheckboxExampleState();
}

class _CheckboxExampleState extends State<CheckboxExample> {
  static const _files = {'照片原图': 126, '视频': 784, '编辑记录': 18};
  final _selected = ValueNotifier<List<String>>(['照片原图', '编辑记录']);

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final muted = Div.of(context).textColor.withValues(alpha: .62);
    return MyCard(
      title: '相册备份',
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          ValueListenableBuilder<List<String>>(
            valueListenable: _selected,
            builder: (_, values, _) {
              final total = values.fold<int>(0, (sum, name) => sum + _files[name]!);
              final all = values.length == _files.length;
              return Row(
                children: [
                  Expanded(
                    child: Div(
                      style: .new(alignment: .centerStart),
                      child: AndroidCheckbox<bool>.toggle(
                        key: const Key('all-media'),
                        label: '全选',
                        value: all,
                        indeterminate: !all && values.isNotEmpty,
                        onChanged: (on) => _selected.value = on ? _files.keys.toList() : [],
                      ),
                    ),
                  ),
                  Text(
                    '${values.length} 项 · $total MB',
                    style: .new(fontSize: 14, color: muted, direction: .ltr),
                  ),
                  const SizedBox(width: 12),
                ],
              );
            },
          ),
          const AndroidDivider(),
          AndroidCheckboxGroup<String>(
            modelValue: _selected,
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                for (final file in _files.entries)
                  AndroidCheckbox<String>(
                    key: ValueKey(file.key),
                    value: file.key,
                    label: Row(
                      children: [
                        Expanded(child: Text(file.key)),
                        Text(
                          '${file.value} MB',
                          style: .new(color: muted, fontSize: 14, direction: .ltr),
                        ),
                        const SizedBox(width: 12),
                      ],
                    ),
                  ),
                const Div(
                  style: .new(alignment: .centerStart),
                  child: AndroidCheckbox<String>(disabled: true, label: '共享相册（只读）'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
