import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 始终编辑局部草稿，只有向导返回 true 才替换此窗口中的计划。
class const WizardSample({super.key}) extends StatefulWidget {
  @override
  State<WizardSample> createState() => _Backups();
}

class _Backups extends State<WizardSample> {
  String _name = '工作文档';
  String _when = '每周';
  bool _pictures = false;
  bool _configured = false;

  Widget _summary(String name, String when, bool pictures) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      WinPropertyRow('计划名称', name, leading: const WinIcon(.sync)),
      WinPropertyRow('备份内容', pictures ? '文档、图片' : '文档'),
      WinPropertyRow('运行时间', when),
      const WinPropertyRow('目标位置', '备份盘 (E:)'),
    ],
  );

  Future<void> _setup() async {
    var name = _name;
    var when = _when;
    var pictures = _pictures;
    final ok = await WinWizard.show(
      context,
      title: '设置备份',
      icon: const WinIcon(.sync),
      pages: [
        .new(
          '要备份哪些文件？',
          description: '输入备份计划的名称。文档默认包含在计划中。',
          builder: (_) => StatefulBuilder(
            builder: (context, update) => Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              spacing: 14,
              children: [
                DemoField(
                  '计划名称',
                  Input(key: const ValueKey('plan-name'), value: name, onChanged: (v) => update(() => name = v)),
                ),
                Checkbox.toggle(
                  key: const ValueKey('include-images'),
                  label: '同时备份图片',
                  value: pictures,
                  onChanged: (v) => update(() => pictures = v),
                ),
              ],
            ),
          ),
          validate: () => name.trim().isEmpty ? '请输入计划名称。' : null,
        ),
        .new(
          '多久运行一次备份？',
          description: '可以随时返回这一步更改运行时间。',
          builder: (_) => StatefulBuilder(
            builder: (_, update) => WinRadioButtons<String>(
              options: const [
                .new(value: '每天'),
                .new(value: '每周'),
                .new(value: '每月'),
              ],
              value: when,
              onChanged: (v) => update(() => when = v!),
            ),
          ),
        ),
        .new(
          '确认备份设置',
          description: '选择“完成”将更新此示例中的计划，不会读取文件或创建系统任务。',
          builder: (_) => _summary(name.trim(), when, pictures),
        ),
      ],
    );
    if (mounted && ok) {
      setState(() {
        _configured = true;
        _name = name.trim();
        _when = when;
        _pictures = pictures;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 14,
    children: [
      WinCommandLink(
        key: const ValueKey('backup'),
        title: _configured ? '更改设置' : '设置备份',
        note: '选择文件、指定时间并确认计划。仅保存在本窗口。',
        onPressed: _setup,
      ),
      DemoGroup(_configured ? '当前计划' : '建议的备份计划', [_summary(_name, _when, _pictures)]),
      const Text('Alt + B 上一步，Alt + N 下一步，Alt + F 完成。按 Esc 放弃本次更改。'),
    ],
  );
}
