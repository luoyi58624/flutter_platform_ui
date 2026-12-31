import 'package:android_ui/android_ui.dart' show AndroidComponents, Icons;
import 'package:core_widgets/base_widgets.dart'
    show
        Button,
        ButtonGroup,
        Checkbox,
        CheckboxGroup,
        Components,
        ComponentVariant,
        Dropdown,
        Form,
        FormItem,
        IconButton,
        Radio,
        RadioGroup,
        RequiredFormRule,
        Slider,
        Switch;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show PlatformMenuStyle;
import 'package:ios_ui/ios_ui.dart' show IosComponents;
import 'package:win_ui/win_ui.dart' show WinComponents;

import 'example_page.dart';

/// 用同一组交互对比各平台的组件实现。离开示例时恢复进入前的实现。
class ComponentsPage extends StatefulWidget {
  const ComponentsPage({super.key});

  @override
  State<ComponentsPage> createState() => _ComponentsPageState();
}

class _ComponentsPageState extends State<ComponentsPage> {
  final _original = Components.instance;
  late final _platforms = <String, Components>{
    '默认': _original,
    'Android M2': const AndroidComponents(version: .m2),
    'Android M3': const AndroidComponents(version: .m3),
    'iOS 18': const IosComponents(version: .ios18),
    'iOS 26': const IosComponents(version: .ios26),
    'Windows 7': const WinComponents(win7: true),
    'Windows 10': const WinComponents(),
  };
  String _platform = '默认';

  String _action = '';
  bool _saving = false;
  int _quantity = 1;
  double _fontSize = 20;
  Alignment _alignment = .center;
  Set<String> _formats = {'粗体'};

  final _settings = <String, dynamic>{
    'network': null,
    'files': <String>[],
    'automatic': true,
    'notify': false,
    'volume': 40.0,
    'hours': <double>[9, 18],
  };
  String _saved = '';

  @override
  void dispose() {
    Components.instance = _original;
    super.dispose();
  }

  void _switchPlatform(String name) {
    if (name == _platform) return;
    setState(() {
      _platform = name;
      Components.instance = _platforms[name]!;
    });
  }

  Widget _platformMenu() => Dropdown(
    placement: .bottomEnd,
    builder: (context) => Menu.popup(
      context,
      style: PlatformMenuStyle.resolve(const .new(style: .new(width: 192))),
      items: [
        for (final name in _platforms.keys)
          .new(
            title: name,
            selected: name == _platform,
            trailing: name == _platform ? Icons.check : null,
            onPressed: () => _switchPlatform(name),
          ),
      ],
    ),
    child: Div(
      semantics: .new(button: true, label: '切换平台，当前为$_platform'),
      style: const .new(
        padding: .symmetric(horizontal: 12, vertical: 9),
        border: .all(borderColor: .new(0xffd7dfeb)),
        borderRadius: .all(.circular(9)),
        cursor: SystemMouseCursors.click,
        iconSize: 18,
        fontSize: 14,
        onHover: .new(bgColor: .new(0xfff1f5fb)),
      ),
      child: Row(mainAxisSize: .min, spacing: 8, children: [Text(_platform), const Icon(Icons.expand_more)]),
    ),
  );

  Widget _section(String name, String title, List<Widget> children) => Div(
    style: const .new(
      padding: .all(18),
      bgColor: .new(0xffffffff),
      border: .all(borderColor: .new(0xffe4e9f1)),
      borderRadius: .all(.circular(14)),
    ),
    child: Column(
      crossAxisAlignment: .start,
      spacing: 14,
      children: [
        Wrap(
          crossAxisAlignment: .center,
          spacing: 10,
          children: [
            Text(name, style: const .new(fontSize: 18, fontWeight: .w600)),
            Text(title, style: const .new(fontSize: 13, color: .new(0xff61728a))),
          ],
        ),
        ...children,
      ],
    ),
  );

  Future<void> _save() async {
    setState(() => _saving = true);
    await Future<void>.delayed(const .new(seconds: 1));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _action = '已保存';
    });
  }

  Widget _buttons() => _section('Button', _action.isEmpty ? '按钮' : _action, [
    Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: .center,
      children: [
        for (final (label, variant) in const <(String, ComponentVariant)>[
          ('默认', .base),
          ('填充', .flat),
          ('描边', .outline),
          ('文字', .text),
        ])
          Button(
            type: variant == .base ? null : .primary,
            variant: variant,
            onTap: (_) => setState(() => _action = '已点击「$label」'),
            child: label,
          ),
        const Button(disabled: true, child: '禁用'),
      ],
    ),
    Button(block: true, type: .primary, loading: _saving, onTap: (_) => _save(), child: '保存'),
  ]);

  Widget _iconButtons() => _section('IconButton', '图标按钮', [
    Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        IconButton(
          icon: Icons.remove,
          tooltip: '减少',
          disabled: _quantity == 0,
          onTap: (_) => setState(() => _quantity--),
        ),
        Text('$_quantity', style: const .new(fontSize: 18, fontWeight: .w600)),
        IconButton(icon: Icons.add, tooltip: '增加', type: .primary, onTap: (_) => setState(() => _quantity++)),
        IconButton(
          icon: Icons.delete_outline,
          tooltip: '清零',
          type: .error,
          disabled: _quantity == 0,
          onTap: (_) => setState(() => _quantity = 0),
        ),
      ],
    ),
  ]);

  Widget _buttonGroups() => _section('ButtonGroup', '按钮组', [
    Div(
      style: .new(
        width: '100%',
        minHeight: 80,
        alignment: _alignment,
        padding: const .all(12),
        borderRadius: .circular(10),
        bgColor: const .new(0xfff3f6fb),
        fontSize: _fontSize,
        fontWeight: _formats.contains('粗体') ? .bold : .normal,
        fontStyle: _formats.contains('斜体') ? .italic : .normal,
        textDecorationLine: _formats.contains('下划线') ? .underline : .none,
      ),
      child: 'Hello, Flutter!',
    ),
    ButtonGroup<int>(
      block: true,
      onChanged: (delta) => setState(() => _fontSize = delta == 0 ? 20 : (_fontSize + delta).clamp(12, 32).toDouble()),
      children: [
        .new(value: -2, label: '缩小', disabled: _fontSize <= 12),
        .new(value: 0, label: '重置字号'),
        .new(value: 2, label: '放大', disabled: _fontSize >= 32),
      ],
    ),
    ButtonGroup<Alignment>.single(
      block: true,
      value: _alignment,
      onChanged: (value) => setState(() => _alignment = value),
      children: const [
        .new(value: Alignment.centerLeft, label: '居左'),
        .new(value: Alignment.center, label: '居中'),
        .new(value: Alignment.centerRight, label: '居右'),
      ],
    ),
    ButtonGroup<Set<String>>.multi(
      block: true,
      value: _formats,
      onChanged: (value) => setState(() => _formats = value),
      children: [
        for (final label in const ['粗体', '斜体', '下划线']) .new(value: label, label: label),
      ],
    ),
  ]);

  /// 字段只声明 prop，不再各自维护一份 value 或 onChanged。
  Widget _formControls() => _section('表单控件', '同步偏好', [
    Column(
      crossAxisAlignment: .stretch,
      children: [
        const FormItem(
          label: 'RadioGroup · 网络环境',
          prop: 'network',
          child: RadioGroup<String>(
            child: Wrap(
              spacing: 16,
              children: [
                Radio(value: '仅 Wi-Fi', label: '仅 Wi-Fi'),
                Radio(value: '所有网络', label: '所有网络'),
              ],
            ),
          ),
        ),
        const FormItem(
          label: 'CheckboxGroup · 同步内容（最多两项）',
          prop: 'files',
          child: CheckboxGroup<String>(
            max: 2,
            child: Wrap(
              spacing: 16,
              children: [
                Checkbox(value: '文档', label: '文档'),
                Checkbox(value: '照片', label: '照片'),
                Checkbox(value: '视频', label: '视频'),
              ],
            ),
          ),
        ),
        const FormItem(
          prop: 'automatic',
          child: Switch(label: '自动同步'),
        ),
        const FormItem(
          prop: 'notify',
          child: Checkbox.toggle(label: '同步完成后通知我'),
        ),
        Builder(
          builder: (context) {
            final volume = Form.maybeOf(context, listen: true, prop: 'volume')!.formData['volume'] as double;
            return FormItem(
              prop: 'volume',
              label: 'Slider · 提示音量 ${volume.round()}%',
              child: const Slider<double>(step: 5),
            );
          },
        ),
        Builder(
          builder: (context) {
            final hours = Form.maybeOf(context, listen: true, prop: 'hours')!.formData['hours'] as List<double>;
            return FormItem(
              prop: 'hours',
              label: 'Slider.range · 同步时段 ${hours.first.round()}:00 – ${hours.last.round()}:00',
              child: const Slider<List<double>>.range(max: 24, step: 1, disableSwap: true),
            );
          },
        ),
        Builder(
          builder: (context) {
            final form = Form.of(context);
            return Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                Button(
                  type: .primary,
                  child: '提交',
                  onTap: (_) {
                    final valid = form.submit();
                    final files = (_settings['files'] as List<String>).join('、');
                    setState(() {
                      _saved = valid ? '已提交：${_settings['network']} · $files' : '';
                    });
                  },
                ),
                Button(
                  child: '重置',
                  onTap: (_) {
                    form.reset();
                    setState(() => _saved = '');
                  },
                ),
              ],
            );
          },
        ),
        if (_saved.isNotEmpty) Padding(padding: const .only(top: 12), child: Text(_saved)),
      ],
    ),
  ]);

  @override
  Widget build(BuildContext context) {
    final components = _platforms[_platform]!;
    // createState 只在挂载时分派。局部重挂组件，保留本页数据、路由和应用状态。
    // 表单留在重挂范围外，切换平台不会把编辑中的值当成新的重置基准。
    return Form(
      model: _settings,
      labelPosition: .top,
      rules: const {
        'network': [RequiredFormRule(message: '请选择网络环境')],
        'files': [RequiredFormRule(message: '请至少选择一种内容')],
      },
      child: Div(
        key: ObjectKey(components),
        style: components.style,
        child: ExamplePage(
          title: '组件示例',
          trailing: _platformMenu(),
          child: Div(
            style: const .new(bgColor: .new(0xfff5f7fb), alignment: .topCenter),
            child: SizedBox(
              width: 720,
              child: Scroll(
                key: const PageStorageKey('components'),
                padding: const .all(16),
                spacing: 16,
                children: [_buttons(), _iconButtons(), _buttonGroups(), _formControls()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
