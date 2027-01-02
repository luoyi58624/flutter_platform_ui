import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 媒体备份：全选行本身不是一个业务选项，只随可用选项的集合更新。
class const CheckboxExample({super.key}) extends StatefulWidget {
  @override
  State<CheckboxExample> createState() => _CheckboxExampleState();
}

class _CheckboxExampleState extends State<CheckboxExample> {
  final _filesToSync = ValueNotifier<List<String>>(['照片原图', '编辑记录']);

  @override
  void dispose() {
    _filesToSync.dispose();
    super.dispose();
  }

  static const _files = {'照片原图': 126, '视频': 784, '编辑记录': 18};

  @override
  Widget build(BuildContext context) {
    final muted = Div.of(context).textColor.withValues(alpha: .62);
    return MyCard(
      title: '相册备份',
      child: CheckboxGroup<String>(
        modelValue: _filesToSync,
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Div(
                    style: .new(alignment: .centerStart),
                    child: Checkbox.indeterminate(_files.keys, key: const Key('all-media'), label: '全选'),
                  ),
                ),
                Builder(
                  builder: (context) {
                    final values = CheckboxGroup.of(context).value;
                    final total = values.fold<int>(0, (sum, name) => sum + _files[name]!);
                    return Text(
                      '${values.length} 项 · $total MB',
                      style: .new(fontSize: 14, color: muted, direction: .ltr),
                    );
                  },
                ),
                const SizedBox(width: 12),
              ],
            ),
            const Divider(),
            for (final file in _files.entries)
              Checkbox<String>(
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
              child: Checkbox.toggle(disabled: true, label: '共享相册（只读）'),
            ),
          ],
        ),
      ),
    );
  }
}
