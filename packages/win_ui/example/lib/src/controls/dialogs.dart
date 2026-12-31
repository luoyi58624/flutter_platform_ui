import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 对话框均只修改当前窗口里的示例文件，所有结果在关闭后回显。
class const DialogSample({super.key}) extends StatefulWidget {
  @override
  State<DialogSample> createState() => _Dialogs();
}

class _Dialogs extends State<DialogSample> {
  static const _options = <WinMessageButtons, String>{
    .ok: '确定',
    .okCancel: '确定、取消',
    .yesNo: '是、否',
    .yesNoCancel: '是、否、取消',
    .retryCancel: '重试、取消',
    .abortRetryIgnore: '中止、重试、忽略',
    .cancelTryContinue: '取消、重试、继续',
  };
  static const _icons = <WinStockSymbol, String>{.information: '信息', .question: '问题', .warning: '警告', .error: '错误'};
  WinMessageButtons _buttons = .yesNoCancel;
  WinStockSymbol _icon = .question;
  String _name = '会议纪要.txt';
  bool _readOnly = false;
  String _result = '选择一项操作查看返回值。';

  void _report(String value) {
    if (mounted) setState(() => _result = value);
  }

  Future<void> _message() async {
    final result = await WinMessageBox.show(
      context,
      title: '记事本',
      icon: _icon,
      buttons: _buttons,
      message: switch (_buttons) {
        .ok => '已保存“$_name”。',
        .yesNo || .yesNoCancel => '是否保存对“$_name”的更改？',
        .okCancel => '确定关闭“$_name”吗？',
        _ => '无法保存“$_name”。文件正在使用中。',
      },
    );
    _report('消息框：${result.label}');
  }

  Future<void> _task() async {
    final response = await WinTaskDialog<String>(
      title: '复制文件',
      instruction: '替换或跳过文件',
      message: '目标文件夹中已有一个名为“$_name”的文件。',
      links: const [
        .new('替换', '替换目标中的文件', note: '用当前副本覆盖同名文件。'),
        .new('保留两个文件', '保留两个文件', note: '自动为副本生成新的名称。'),
      ],
      buttons: const [.new('取消', '取消')],
      details: const Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [WinPropertyRow('来源', '桌面'), WinPropertyRow('目标', '文档')],
      ),
      verification: '为其余 3 个冲突执行此操作',
    ).show(context);
    _report(
      response == null || response.value == '取消'
          ? '已取消复制。'
          : '${response.value} · ${response.checked ? '应用到所有冲突' : '仅本次'}',
    );
  }

  Future<void> _rename() async {
    final name = await WinDialog.prompt(
      context,
      title: '重命名',
      message: '文件名：',
      initialValue: _name,
      maxLength: 48,
      validate: (s) => RegExp(r'[\\/:*?"<>|]').hasMatch(s) ? '文件名包含无法使用的字符。' : null,
    );
    if (!mounted || name == null) return;
    setState(() {
      _name = name;
      _result = '已更改文件名。';
    });
  }

  /// “应用”刷新外层属性但保留对话框，“取消”只丢弃此后尚未应用的编辑。
  Future<void> _properties() async {
    var draft = _readOnly;
    await WinDialog.show<bool>(
      context,
      width: 420,
      builder: (_) => StatefulBuilder(
        builder: (context, update) => WinPropertySheet<int>(
          title: '$_name 属性',
          icon: const WinStockIcon(.text),
          height: 224,
          onApply: draft == _readOnly
              ? null
              : () {
                  if (!mounted) return false;
                  setState(() {
                    _readOnly = draft;
                    _result = '属性已应用。';
                  });
                  update(() {});
                  return true;
                },
          tabs: [
            .new(
              value: 0,
              label: const Text('常规'),
              child: Column(
                crossAxisAlignment: .stretch,
                mainAxisSize: .min,
                children: [
                  WinPropertyRow('名称', _name, leading: const WinStockIcon(.text)),
                  const WinPropertyRow('位置', '桌面'),
                  WinPropertyRow(
                    '属性',
                    WinCheckbox(
                      key: const ValueKey('draft-readonly'),
                      value: draft,
                      label: '只读',
                      onChanged: (v) => update(() => draft = v),
                    ),
                  ),
                ],
              ),
            ),
            const .new(
              value: 1,
              label: Text('详细信息'),
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  WinPropertyRow('类型', '文本文档'),
                  WinPropertyRow('大小', '738 字节'),
                  WinPropertyRow('所有者', 'Windows'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('消息框', [
        DemoField(
          '按钮',
          WinComboBox<WinMessageButtons>(
            value: _buttons,
            options: [for (final pair in _options.entries) .new(value: pair.key, label: pair.value)],
            onChanged: (v) => setState(() => _buttons = v ?? .ok),
          ),
        ),
        DemoField(
          '图标',
          WinComboBox<WinStockSymbol>(
            value: _icon,
            options: [
              for (final pair in _icons.entries)
                .new(value: pair.key, label: pair.value, leading: WinStockIcon(pair.key)),
            ],
            onChanged: (v) => setState(() => _icon = v ?? .information),
          ),
        ),
        WinButton(key: const ValueKey('message'), onTap: (_) => _message(), child: '显示消息框'),
      ]),
      DemoGroup('文件对话框', [
        Row(
          spacing: 9,
          children: [
            const WinStockIcon(.text, size: 28),
            Expanded(child: DemoLine(_name)),
            if (_readOnly) const Text('只读'),
          ],
        ),
        DemoCommands([
          WinButton(key: const ValueKey('task'), onTap: (_) => _task(), child: '复制文件…'),
          WinButton(onTap: (_) => _rename(), child: '重命名…'),
          WinButton(key: const ValueKey('properties'), onTap: (_) => _properties(), child: '属性…'),
        ]),
      ]),
      WinInfoBar(_result),
    ],
  );
}
