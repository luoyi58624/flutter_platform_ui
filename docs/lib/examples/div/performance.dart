import 'package:core_widgets/cores.dart' show Div;
// 与仓库里的 toggle_test 使用同一个空占位，不在示例中复制渲染对象。
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:material_ui/material_ui.dart';

/// 手动从空占位切到 100 行。控件用 Flutter 实现，选中 Div 不会提前挂载它。
class PerformanceExample extends StatefulWidget {
  const PerformanceExample({super.key});

  @override
  State<PerformanceExample> createState() => _PerformanceExampleState();
}

class _PerformanceExampleState extends State<PerformanceExample> {
  // #region rows
  static const _blue = Color(0xff0066cc);
  static const _cases = [
    (name: '宽高', flutter: SizedBox(width: 48, height: 8), div: Div(style: Style(width: 48, height: 8))),
    (
      name: '背景色',
      flutter: SizedBox(width: 48, height: 8, child: ColoredBox(color: _blue)),
      div: Div(style: Style(width: 48, height: 8, bgColor: _blue)),
    ),
    (
      name: '文字',
      flutter: Text('Ag', style: ResolvedStyle.initialTextStyle, textScaler: TextScaler.noScaling, maxLines: 1),
      div: Div(child: 'Ag', style: Style(maxLines: 1)),
    ),
  ];
  // #endregion rows

  final _content = ValueNotifier<Widget>(EmptyWidget.instance);
  final _times = <Widget, int>{};
  int _index = 0;
  bool _useDiv = false;

  Widget get _row => _useDiv ? _cases[_index].div : _cases[_index].flutter;
  bool get _visible => _content.value != EmptyWidget.instance;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  void _select(int index, bool useDiv) {
    setState(() {
      _content.value = EmptyWidget.instance;
      _index = index;
      _useDiv = useDiv;
    });
  }

  // #region measure
  /// 等到帧开始才计时，不把点击后等待下一帧的时间算进去。
  void _toggle(bool show) {
    if (!show) {
      setState(() => _content.value = EmptyWidget.instance);
      return;
    }

    final row = _row;
    final rows = Column(children: List<Widget>.filled(100, row));
    WidgetsBinding.instance.scheduleFrameCallback((_) {
      if (!mounted || row != _row || _visible) return;
      final watch = Stopwatch()..start();
      _content.value = rows;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        watch.stop();
        if (mounted) setState(() => _times[row] = watch.elapsedMicroseconds);
      });
    });
  }
  // #endregion measure

  @override
  Widget build(BuildContext context) {
    final pair = _cases[_index];
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              Wrap(
                spacing: 6,
                children: [
                  for (final (index, item) in _cases.indexed)
                    _option(item.name, index == _index, () => _select(index, _useDiv)),
                ],
              ),
              Row(
                spacing: 8,
                children: [
                  Expanded(child: _option('Flutter', !_useDiv, () => _select(_index, false), row: pair.flutter)),
                  Expanded(child: _option('Div', _useDiv, () => _select(_index, true), row: pair.div)),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_visible ? '已挂载 100 行' : '挂载 100 行'),
                  Semantics(
                    label: '挂载 100 行',
                    child: Switch(value: _visible, onChanged: _toggle),
                  ),
                ],
              ),
              Flexible(
                child: Container(
                  height: 116,
                  alignment: Alignment.topCenter,
                  decoration: BoxDecoration(color: const Color(0xfff1f5f4), borderRadius: BorderRadius.circular(10)),
                  clipBehavior: Clip.antiAlias,
                  // 只固定样本的文字环境，不改变外层控件的系统缩放。
                  child: DefaultTextStyle(
                    style: ResolvedStyle.initialTextStyle,
                    child: MediaQuery.withNoTextScaling(
                      child: SingleChildScrollView(
                        child: ValueListenableBuilder<Widget>(
                          valueListenable: _content,
                          builder: (_, content, _) => content,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                !_visible ? 'EmptyWidget · 0 行' : ['48 × 8 · 透明盒子', '48 × 8 · 蓝色背景', 'Ag · 单行文字'][_index],
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(String label, bool selected, VoidCallback onTap, {Widget? row}) {
    final us = _times[row];
    return Semantics(
      selected: selected,
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: selected ? Colors.white : const Color(0xff28534c),
          backgroundColor: selected ? const Color(0xff087565) : const Color(0xffeaf1ef),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text(label), if (row != null) Text(us == null ? '未测量' : '${(us / 1000).toStringAsFixed(3)} ms')],
        ),
      ),
    );
  }
}
