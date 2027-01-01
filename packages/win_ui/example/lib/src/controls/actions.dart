import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 输出命令共用同一份文档状态，用主操作、下拉菜单和长按按钮体验相同的结果。
class const ActionSample({super.key}) extends StatefulWidget {
  @override
  State<ActionSample> createState() => _Actions();
}

class _Actions extends State<ActionSample> {
  static const _types = ['PDF', 'XPS', 'PNG'];
  String _type = _types.first;
  int _copies = 1;
  bool _locked = false, _pin = false;
  String _result = '就绪';
  int _count = 0;

  void _export(String type) => setState(() {
    _type = type;
    _count++;
    _result = '第 $_count 次导出：工作计划.${type.toLowerCase()}，共 $_copies 份';
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('按钮', [
        DemoCommands([
          Button(
            key: const ValueKey('export'),
            type: .primary,
            disabled: _locked,
            onTap: (_) => _export(_type),
            child: '导出',
          ),
          WinSplitButton(
            child: '导出为 $_type',
            disabled: _locked,
            menuLabel: '其他导出格式',
            onPressed: () => _export(_type),
            items: [
              for (final type in _types)
                .new(title: '导出为 $type', selected: _type == type, onPressed: () => _export(type)),
            ],
          ),
          WinDropDownButton(
            disabled: _locked,
            items: [
              for (final type in _types)
                .new(title: type, selected: _type == type, onPressed: () => setState(() => _type = type)),
            ],
            child: '默认格式',
          ),
          WinToggleButton(
            key: const ValueKey('pin'),
            value: _pin,
            onChanged: _locked ? null : (v) => setState(() => _pin = v),
            child: '固定到常用',
          ),
        ]),
        DemoCommands([
          const Text('份数：'),
          WinRepeatButton(
            key: const ValueKey('copies-minus'),
            style: const .new(minWidth: 32, padding: .zero),
            semanticLabel: '减少份数',
            onPressed: _locked || _copies == 1 ? null : () => setState(() => _copies--),
            child: const WinIcon(.remove, size: 12),
          ),
          SizedBox(width: 36, child: Center(child: Text('$_copies'))),
          WinRepeatButton(
            key: const ValueKey('copies-plus'),
            style: const .new(minWidth: 32, padding: .zero),
            semanticLabel: '增加份数',
            onPressed: _locked || _copies == 99 ? null : () => setState(() => _copies++),
            child: const WinIcon(.add, size: 12),
          ),
          const Text('按住可连续调整'),
        ]),
        Checkbox.toggle(label: '禁用导出命令', value: _locked, onChanged: (v) => setState(() => _locked = v)),
      ]),
      DemoGroup('命令链接', [
        WinCommandLink(
          title: '使用当前设置导出',
          note: '工作计划 · $_type · $_copies 份${_pin ? ' · 已固定' : ''}',
          onPressed: _locked ? null : () => _export(_type),
        ),
        WinHyperlink(
          '恢复默认格式和份数',
          onPressed: () => setState(() {
            _type = _types.first;
            _copies = 1;
          }),
        ),
      ]),
      WinInfoBar(_result, severity: _count == 0 ? .info : .success),
    ],
  );
}

/// 复选组和单选组分别展示独立选项、半选状态和互斥选择。
class const ToggleSample({super.key}) extends StatefulWidget {
  @override
  State<ToggleSample> createState() => _Toggles();
}

class _Toggles extends State<ToggleSample> {
  static const _channels = ['邮件', '日历', '消息'];
  static const _quiet = ['始终提醒', '仅工作时间', '仅重要通知'];
  final _selected = <String>{'邮件', '日历'};
  String _policy = _quiet.first;
  bool _on = true, _sound = true;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .start,
    spacing: 12,
    children: [
      Switch(label: '允许通知', value: _on, onChanged: (v) => setState(() => _on = v)),
      DemoPair(
        DemoGroup('通知来源', [
          Checkbox.toggle(
            label: '全部选择',
            disabled: !_on,
            value: _selected.length == _channels.length,
            indeterminate: _selected.isNotEmpty && _selected.length < _channels.length,
            onChanged: (v) => setState(() => v ? _selected.addAll(_channels) : _selected.clear()),
          ),
          for (final item in _channels)
            Padding(
              padding: const .only(left: 18),
              child: Checkbox.toggle(
                label: item,
                disabled: !_on,
                value: _selected.contains(item),
                onChanged: (v) => setState(() => v ? _selected.add(item) : _selected.remove(item)),
              ),
            ),
        ]),
        DemoGroup('通知方式', [
          for (final item in _quiet)
            Radio.toggle(
              toggleable: false,
              label: item,
              disabled: !_on,
              value: _policy == item,
              onChanged: (_) => setState(() => _policy = item),
            ),
          Switch(label: '播放声音', disabled: !_on, value: _sound, onChanged: (v) => setState(() => _sound = v)),
        ]),
      ),
      WinInfoBar(!_on || _selected.isEmpty ? '通知已关闭' : '${_selected.join('、')}：$_policy，${_sound ? '有声音' : '静音'}'),
    ],
  );
}

/// 把同一组有界历史通过工具栏、菜单和快捷操作展示，不访问系统设备。
class const BarSample({super.key}) extends StatefulWidget {
  @override
  State<BarSample> createState() => _Bars();
}

class _Bars extends State<BarSample> {
  static const _items = <(WinSymbol, String)>[
    (.wifi, '无线网络'),
    (.bluetooth, '蓝牙'),
    (.moon, '夜间模式'),
    (.airplane, '飞行模式'),
    (.volume, '声音'),
    (.projection, '投影'),
    (.camera, '摄像头'),
    (.battery, '节电模式'),
  ];
  final _on = <int>{0, 1, 4};
  final _history = <int>[];
  String _message = '将窗口横向缩窄，可在“更多命令”中继续操作。';

  void _toggle(int index, {bool undo = false}) => setState(() {
    if (!_on.remove(index)) _on.add(index);
    if (!undo) {
      if (_history.length == 32) _history.removeAt(0);
      _history.add(index);
    }
    _message = '${undo ? '已撤销：' : ''}${_items[index].$2}${_on.contains(index) ? '已打开' : '已关闭'}';
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('工具栏', [
        WinCommandBar(
          commands: [
            for (final (i, entry) in _items.indexed)
              .new(tooltip: entry.$2, child: WinIcon(entry.$1), selected: _on.contains(i), onPressed: () => _toggle(i)),
            .new(
              tooltip: '撤销',
              child: const WinIcon(.undo),
              onPressed: _history.isEmpty ? null : () => _toggle(_history.removeLast(), undo: true),
            ),
          ],
          secondary: [
            .new(
              title: '关闭所有操作',
              disabled: _on.isEmpty,
              onPressed: () => setState(() {
                _history.clear();
                _on.clear();
                _message = '已关闭所有操作';
              }),
            ),
          ],
        ),
        Text(_message),
      ]),
      DemoGroup('快速操作', [
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 380 ? 4 : 2;
            return SizedBox(
              height: 70 * (_items.length / columns),
              child: WinUniformGrid(
                columns: columns,
                spacing: 3,
                children: [
                  for (final (i, item) in _items.indexed)
                    WinQuickAction(icon: item.$1, label: item.$2, value: _on.contains(i), onPressed: () => _toggle(i)),
                ],
              ),
            );
          },
        ),
      ]),
      WinStatusBar(message: const DemoLine('当前窗口'), parts: [.new(108, DemoLine('已启用 ${_on.length} 项'))]),
    ],
  );
}
