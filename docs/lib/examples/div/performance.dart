import 'package:core_widgets/cores.dart' show Div;
// 与仓库里的 toggle_test 使用同一个空占位，不在示例中复制渲染对象。
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:core_widgets/style.dart' show ResolvedStyle;
import 'package:material_ui/material_ui.dart';

/// 仅在点击按钮后测量三组挂载耗时，完成后可手动复测。
class PerformanceExample extends StatefulWidget {
  const PerformanceExample({super.key});

  @override
  State<PerformanceExample> createState() => _PerformanceExampleState();
}

class _PerformanceExampleState extends State<PerformanceExample> {
  // #region rows
  static const _blue = Color(0xff0066cc);
  static const _cases = [
    (name: '宽高', flutter: SizedBox(width: 48, height: 8), div: Div(style: .new(width: 48, height: 8))),
    (
      name: '背景色',
      flutter: SizedBox(width: 48, height: 8, child: ColoredBox(color: _blue)),
      div: Div(style: .new(width: 48, height: 8, bgColor: _blue)),
    ),
    (
      name: '文字',
      flutter: Text('Ag', style: ResolvedStyle.initialTextStyle, textScaler: .noScaling, maxLines: 1),
      div: Div(child: 'Ag', style: .new(maxLines: 1)),
    ),
  ];
  // #endregion rows

  final _content = ValueNotifier<Widget>(EmptyWidget.instance);
  bool _running = false;
  Map<Widget, int> _times = const {};

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  // #region measure
  /// 点击后先等一帧，之后每项都等上一项实际卸载再计时。
  Future<void> _run() async {
    if (_running) return;
    _running = true;
    final binding = WidgetsBinding.instance;
    final times = <Widget, int>{};
    final targets = [
      for (final pair in _cases) ...[pair.flutter, pair.div],
    ];

    for (final row in targets) {
      _content.value = EmptyWidget.instance;
      await binding.endOfFrame;
      if (!mounted) return;

      final rows = Column(children: .filled(100, row));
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

    _content.value = EmptyWidget.instance;
    setState(() {
      _times = times;
      _running = false;
    });
  }
  // #endregion measure

  @override
  Widget build(BuildContext context) {
    return Material(
      type: .transparency,
      child: Center(
        child: ConstrainedBox(
          constraints: const .new(maxWidth: 480),
          child: Column(
            spacing: 6,
            children: [
              FilledButton(onPressed: _run, child: const Text('开始测试')),
              Flexible(
                child: Stack(
                  children: [
                    Positioned.fill(child: ExcludeSemantics(child: IgnorePointer(child: _samples()))),
                    ColoredBox(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: SingleChildScrollView(child: _results()),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 样本在表格背后正常布局和绘制，不替换表格，也不改变它的尺寸。
  Widget _samples() => DefaultTextStyle(
    style: ResolvedStyle.initialTextStyle,
    child: MediaQuery.withNoTextScaling(
      child: SingleChildScrollView(
        primary: false,
        child: Center(
          child: ValueListenableBuilder<Widget>(valueListenable: _content, builder: (_, content, _) => content),
        ),
      ),
    ),
  );

  /// 表格始终显示，六项测完后一次更新读数。
  Widget _results() {
    final rows = [
      ['场景', 'Flutter', 'Div', '耗时差'],
    ];
    for (final pair in _cases) {
      final flutter = _times[pair.flutter];
      final div = _times[pair.div];
      if (flutter == null || div == null) {
        rows.add([pair.name, '—', '—', '—']);
        continue;
      }
      final difference = flutter == 0 ? null : (div - flutter) * 100 / flutter;
      rows.add([
        pair.name,
        '${(flutter / 1000).toStringAsFixed(3)} ms',
        '${(div / 1000).toStringAsFixed(3)} ms',
        difference == null ? '—' : '${difference > 0 ? '+' : ''}${difference.toStringAsFixed(1)}%',
      ]);
    }
    return Table(
      columnWidths: const {0: FlexColumnWidth(0.7), 3: FlexColumnWidth(0.8)},
      defaultVerticalAlignment: .middle,
      border: const .new(horizontalInside: .new(color: .new(0x33888888))),
      children: [
        for (final (index, row) in rows.indexed)
          .new(
            decoration: index == 0 ? const BoxDecoration(color: .new(0x1a087565)) : null,
            children: [
              for (final value in row)
                Padding(
                  padding: const .all(4),
                  child: FittedBox(
                    fit: .scaleDown,
                    child: Text(value, style: .new(fontWeight: index == 0 ? .w600 : .normal)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
