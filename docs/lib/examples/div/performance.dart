import 'package:core_widgets/cores.dart' show Div;
// 与仓库里的 toggle_test 使用同一个空占位，不在示例中复制渲染对象。
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:material_ui/material_ui.dart';

/// 一次对照三组挂载耗时，也可以选中表格里的单项复测。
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
  bool _running = false;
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
    if (_running) return;
    setState(() {
      _content.value = EmptyWidget.instance;
      _index = index;
      _useDiv = useDiv;
    });
  }

  void _toggle(bool show) {
    if (show) {
      _run();
    } else {
      setState(() => _content.value = EmptyWidget.instance);
    }
  }

  // #region measure
  /// 全部测试和单项复测走同一条路径，每项只挂载一次。
  Future<void> _run({bool all = false}) async {
    if (_running) return;
    final targets = all
        ? [
            for (final pair in _cases) ...[pair.flutter, pair.div],
          ]
        : [_row];
    final binding = WidgetsBinding.instance;
    final times = <Widget, int>{};
    setState(() => _running = true);

    for (final row in targets) {
      // 先让上一项实际卸载，不能在同一帧里清空又换入下一项。
      _content.value = EmptyWidget.instance;
      await binding.endOfFrame;
      if (!mounted) return;

      final rows = Column(children: List<Widget>.filled(100, row));
      final watch = Stopwatch();
      binding.scheduleFrameCallback((_) {
        if (!mounted) return;
        watch.start();
        _content.value = rows;
      });
      binding.addPostFrameCallback((_) => watch.stop());
      await binding.endOfFrame;
      if (!mounted) return;
      times[row] = watch.elapsedMicroseconds;
    }

    // 表格只在计时结束后刷新；单测时保留样本供查看。
    setState(() {
      _times.addAll(times);
      if (all) _content.value = EmptyWidget.instance;
      _running = false;
    });
  }
  // #endregion measure

  @override
  Widget build(BuildContext context) {
    final total = _cases.length * 2;
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0xff087565),
                      animationDuration: Duration.zero,
                      splashFactory: NoSplash.splashFactory,
                    ),
                    onPressed: _running ? null : () => _run(all: true),
                    child: const Text('全部测试'),
                  ),
                  Text(_running ? '测试中…' : '已测 ${_times.length} / $total 项'),
                ],
              ),
              Table(
                columnWidths: const {0: FlexColumnWidth(0.7), 3: FlexColumnWidth(0.8)},
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    children: [
                      for (final title in ['场景', 'Flutter', 'Div', '耗时差'])
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                  for (final (index, pair) in _cases.indexed)
                    TableRow(
                      children: [
                        FittedBox(fit: BoxFit.scaleDown, child: Text(pair.name)),
                        _cell(index, false),
                        _cell(index, true),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_difference(_times[pair.flutter], _times[pair.div])),
                        ),
                      ],
                    ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('${_cases[_index].name} · ${_useDiv ? 'Div' : 'Flutter'}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('挂载 100 行'),
                  Semantics(
                    label: '挂载 100 行',
                    child: Switch(value: !_running && _visible, onChanged: _running ? null : _toggle),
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
                _running
                    ? '每项挂载 100 行'
                    : !_visible
                    ? 'EmptyWidget · 0 行'
                    : ['48 × 8 · 透明盒子', '48 × 8 · 蓝色背景', 'Ag · 单行文字'][_index],
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 以 Flutter 为基准。计时器精度不足时不做除法。
  String _difference(int? flutter, int? div) {
    if (flutter == null || flutter == 0 || div == null) return '—';
    final percent = (div - flutter) * 100 / flutter;
    return '${percent > 0 ? '+' : ''}${percent.toStringAsFixed(1)}%';
  }

  Widget _cell(int index, bool useDiv) {
    final pair = _cases[index];
    final row = useDiv ? pair.div : pair.flutter;
    final selected = row == _row;
    final foreground = selected ? Colors.white : const Color(0xff28534c);
    final us = _times[row];
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Semantics(
        label: '${pair.name} ${useDiv ? 'Div' : 'Flutter'}',
        selected: selected,
        child: TextButton(
          style: TextButton.styleFrom(
            foregroundColor: foreground,
            disabledForegroundColor: foreground,
            backgroundColor: selected ? const Color(0xff087565) : const Color(0xffeaf1ef),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            animationDuration: Duration.zero,
          ),
          onPressed: _running ? null : () => _select(index, useDiv),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(us == null ? '未测量' : '${(us / 1000).toStringAsFixed(3)} ms'),
          ),
        ),
      ),
    );
  }
}
