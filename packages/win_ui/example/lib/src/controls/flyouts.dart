import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 同一组方向切换可对比轻触关闭的表单和带指向箭头的引导提示。
class const FlyoutSample({super.key}) extends StatefulWidget {
  @override
  State<FlyoutSample> createState() => _Flyouts();
}

class _Flyouts extends State<FlyoutSample> {
  static const _sides = <PopupPlacement, String>{.top: '上方', .bottom: '下方', .left: '左侧', .right: '右侧'};
  final _name = GlobalKey<InputState>();
  PopupPlacement _side = .bottom;
  String _item = '会议提醒';
  final _draft = ValueNotifier('');
  bool _done = false;
  bool _dismiss = true;
  bool _tint = false;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Widget _form(BuildContext context, WinFlyoutState flyout) {
    void save() {
      final input = _name.currentState;
      if (input == null || input.isComposing || input.text.trim().isEmpty) return;
      setState(() => _item = input.text.trim());
      flyout.close();
    }

    return Column(
      crossAxisAlignment: .stretch,
      mainAxisSize: .min,
      spacing: 10,
      children: [
        const Text('提醒名称'),
        Input(key: _name, autofocus: true, modelValue: _draft, maxLength: 32, onSubmitted: (_) => save()),
        DemoCommands([
          Button(type: .primary, onTap: (_) => save(), child: '保存'),
          Button(onTap: (_) => flyout.close(), child: '取消'),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('锚点和方向', [
        DemoCommands([
          for (final side in _sides.entries)
            Radio.toggle(
              toggleable: false,
              label: side.value,
              value: _side == side.key,
              onChanged: (_) => setState(() => _side = side.key),
            ),
        ]),
        Checkbox.toggle(value: _dismiss, label: '单击面板外关闭编辑', onChanged: (v) => setState(() => _dismiss = v)),
      ]),
      WinFlyoutSurface(
        dark: ThemeModeProvider.isDark(context),
        translucent: _tint,
        child: Padding(
          padding: const .all(14),
          child: Column(
            crossAxisAlignment: .start,
            mainAxisSize: .min,
            spacing: 12,
            children: [
              Row(
                spacing: 10,
                children: [
                  WinIcon(_done ? .success : .bell, size: 20),
                  Expanded(child: DemoLine(_item)),
                ],
              ),
              DemoCommands([
                WinFlyout(
                  placement: _side,
                  lightDismiss: _dismiss,
                  semanticLabel: '编辑提醒',
                  onOpenChanged: (open) {
                    if (open) _draft.value = _item;
                  },
                  builder: _form,
                  trigger: (_, flyout) =>
                      Button(key: const ValueKey('flyout-edit'), onTap: (_) => flyout.toggle(), child: '编辑…'),
                ),
                WinTeachingTip(
                  placement: _side,
                  title: '完成提醒',
                  message: '可以在这里将提醒标记为已完成，也可以先关闭这条提示。',
                  icon: const WinIcon(.info, size: 18),
                  actionLabel: _done ? '恢复提醒' : '标记完成',
                  action: () => setState(() => _done = !_done),
                  trigger: (_, flyout) =>
                      Button(key: const ValueKey('flyout-tip'), onTap: (_) => flyout.toggle(), child: '查看提示'),
                ),
              ]),
              Switch(value: _tint, label: '半透明背景', onChanged: (v) => setState(() => _tint = v)),
            ],
          ),
        ),
      ),
      const Text('用 Esc 关闭浮出面板。将窗口移到桌面边缘，观察箭头自动翻转。'),
    ],
  );
}
