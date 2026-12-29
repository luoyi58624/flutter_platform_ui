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
        WinButton(key: const ValueKey('find-open'), onTap: (_) => _open(false), child: '查找…'),
        WinButton(key: const ValueKey('replace-open'), onTap: (_) => _open(true), child: '替换…'),
        WinButton(key: const ValueKey('replace-undo'), onTap: (_) => _editor.currentState?.undo(), child: '撤销'),
        WinButton(onTap: (_) => _editor.currentState?.redo(), child: '重做'),
      ]),
      SizedBox(
        height: 182,
        child: WinTextEditor(
          key: _editor,
          value: '周六的骑行路线\n\n08:00　在湖畔公园南门集合。\n09:30　穿过松林，沿湖畔小路骑行。\n12:00　在码头附近午餐。',
          wordWrap: true,
          style: const .new(padding: .all(10), fontSize: 15),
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
    // 同屏对照两套完整预设；两边只共用桌面指定的强调色。
    final preset = ComponentProvider.of(context) as WinComponents;
    final id = aero ? 'aero' : 'ten';
    return WinFluent(
      enabled: modern,
      child: ComponentProvider(
        components: WinComponents(win7: aero, accent: preset.accent),
        child: DemoGroup(
          aero
              ? 'Windows 7 · Aero'
              : modern
              ? 'Windows 10 · 设置'
              : 'Windows 10 · 经典',
          [
            DemoLine('扬声器　${_mute ? 0 : _level.round()}%'),
            WinSlider(
              key: ValueKey('$id-volume'),
              value: _level,
              step: 1,
              onChanged: _mute ? null : (v) => setState(() => _level = v),
            ),
            WinProgressBar(value: _mute ? 0 : _level / 100, height: 14),
            WinCheckbox(
              key: ValueKey('$id-mute'),
              label: '静音',
              value: _mute,
              onChanged: (v) => setState(() => _mute = v),
            ),
            WinButton(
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
        WinCheckbox(
          key: const ValueKey('appearance-high'),
          label: '预览高对比度',
          value: high || _contrast,
          onChanged: high ? null : (v) => setState(() => _contrast = v),
        ),
      ],
    );
  }
}
