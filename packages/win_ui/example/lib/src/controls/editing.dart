import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 和记事本共用查找状态，每个窗口持有自己的文稿及撤销历史。
class const FindSample({super.key}) extends StatefulWidget {
  @override
  State<FindSample> createState() => _FindSampleState();
}

class _FindSampleState extends State<FindSample> {
  final _editor = GlobalKey<InputState>();
  final _search = WinTextSearch(term: '湖畔', replacement: '海边');
  final _text = ValueNotifier('周六的骑行路线\n\n08:00　在湖畔公园南门集合。\n09:30　穿过松林，沿湖畔小路骑行。\n12:00　在码头附近午餐。');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _open(bool replace) {
    final edit = _editor.currentState;
    if (edit == null) return;
    WinFindReplaceDialog.show(context, editor: edit, search: _search, replace: replace, showWrap: true);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoCommands([
        Button(key: const ValueKey('find-open'), onTap: (_) => _open(false), child: '查找…'),
        Button(key: const ValueKey('replace-open'), onTap: (_) => _open(true), child: '替换…'),
        Button(key: const ValueKey('replace-undo'), onTap: (_) => _editor.currentState?.undo(), child: '撤销'),
        Button(onTap: (_) => _editor.currentState?.redo(), child: '重做'),
      ]),
      SizedBox(
        height: 182,
        child: WinTextEditor(
          key: _editor,
          modelValue: _text,
          style: const .new(softWrap: true, padding: .all(10), fontSize: 15),
        ),
      ),
      const Text('选中文字后打开查找，或将两处“湖畔”替换为“海边”。全部替换后，按一次撤销即可还原。'),
    ],
  );
}

/// 左右两份局部预设共享操作值，不会改动桌面或其他窗口的外观。
class const AppearanceSample({super.key}) extends StatefulWidget {
  @override
  State<AppearanceSample> createState() => _AppearanceState();
}

class _AppearanceState extends State<AppearanceSample> {
  double _level = 60;
  bool _mute = false, _contrast = false;

  Widget _panel(bool aero) {
    final modern = !aero && WinFluent.of(context);
    // 只覆盖局部表面，不替换应用的组件实现、选区或滚动策略。
    final id = aero ? 'aero' : 'ten';
    return WinFluent(
      enabled: modern,
      child: Div(
        style: .new(vars: {#win7: aero}),
        child: DemoGroup(
          aero
              ? 'Windows 7 · Aero'
              : modern
              ? 'Windows 10 · 设置'
              : 'Windows 10 · 经典',
          [
            DemoLine('扬声器　${_mute ? 0 : _level.round()}%'),
            Slider<double>(
              key: ValueKey('$id-volume'),
              value: _level,
              step: 1,
              disabled: _mute,
              onChanged: (v) => setState(() => _level = v),
            ),
            Progress(max: 1, value: _mute ? 0 : _level / 100, style: .new(height: 14)),
            Checkbox.toggle(
              key: ValueKey('$id-mute'),
              label: '静音',
              value: _mute,
              onChanged: (v) => setState(() => _mute = v),
            ),
            Button(
              key: ValueKey('$id-default'),
              onTap: (_) => setState(() {
                _level = 60;
                _mute = false;
              }),
              child: '还原默认值',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final high = MediaQuery.highContrastOf(context);
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        const Text('两边共用同一组数值。切换窗口右上角的样式按钮，可对照 Windows 10 的设置和经典外观。'),
        MediaQuery(
          data: MediaQuery.of(context).copyWith(highContrast: high || _contrast),
          child: DemoPair(_panel(true), _panel(false)),
        ),
        Checkbox.toggle(
          key: const ValueKey('appearance-high'),
          label: '预览高对比度',
          value: high || _contrast,
          onChanged: high ? null : (v) => setState(() => _contrast = v),
        ),
      ],
    );
  }
}
