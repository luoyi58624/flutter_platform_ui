import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, Positioned, Scroll, Stack, Text;
import 'package:core_widgets/flutter_widgets.dart';
// 与仓库里的 toggle_test 使用同一个空占位，不在示例中复制渲染对象。
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:core_widgets/style.dart' show ResolvedStyle;
// 只有被计时的 Flutter 对照组使用原生实现。目录、操作、滚动与结果展示均走项目组件。
import 'package:flutter/widgets.dart'
    as baseline
    show ColoredBox, DecoratedBox, Text, TextStyle;

/// 点击后对照 Flutter 基础组件与 Div 的 100 行挂载耗时，完成后可手动复测。
class PerformanceExample extends StatefulWidget {
  const PerformanceExample({super.key});

  @override
  State<PerformanceExample> createState() => _PerformanceExampleState();
}

class _PerformanceExampleState extends State<PerformanceExample> {
  // #region buttons
  static const _label = '确认';
  static const _size = Size(112, 44);
  static const EdgeInsets _padding = .symmetric(horizontal: 16, vertical: 8);
  static const BorderRadius _radius = .all(.circular(8));
  static const _background = Color(0xff2563eb);
  static const _text = baseline.TextStyle(
    inherit: false,
    color: .new(0xffffffff),
    fontSize: 14,
    fontWeight: .w600,
    height: 1.2,
  );

  // 只对比按钮外观。Flutter 用 Center 居中，Div 直接设置 alignment。
  static final _flutterButton = SizedBox.fromSize(
    size: _size,
    child: const baseline.DecoratedBox(
      decoration: BoxDecoration(color: _background, borderRadius: _radius),
      child: Padding(
        padding: _padding,
        child: Center(child: baseline.Text(_label, style: _text, maxLines: 1)),
      ),
    ),
  );

  static final _divButton = Div(
    style: .new(
      width: _size.width,
      height: _size.height,
      padding: _padding,
      alignment: .center,
      borderRadius: _radius,
      bgColor: _background,
      color: _text.color,
      fontSize: _text.fontSize,
      fontWeight: _text.fontWeight,
      lineHeight: _text.height,
      maxLines: 1,
    ),
    child: _label,
  );
  // #endregion buttons

  // #region rows
  static const _blue = Color(0xff0066cc);
  static final _cases = [
    const (
      name: 'SizedBox',
      flutter: SizedBox(width: 48, height: 8),
      div: Div(style: .new(width: 48, height: 8)),
    ),
    const (
      name: 'ColoredBox',
      flutter: SizedBox(
        width: 48,
        height: 8,
        child: baseline.ColoredBox(color: _blue),
      ),
      div: Div(style: .new(width: 48, height: 8, bgColor: _blue)),
    ),
    (
      name: 'Text',
      flutter: baseline.Text(
        'Ag',
        style: ResolvedStyle.initialTextStyle.copyWith(inherit: false),
        textScaler: .noScaling,
        maxLines: 1,
      ),
      div: Div(child: 'Ag', style: .new(maxLines: 1)),
    ),
    (name: 'Button', flutter: _flutterButton, div: _divButton),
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
  Widget build(BuildContext context) => Center(
    child: Div(
      style: const .new(maxWidth: 480),
      child: Column(
        spacing: 6,
        children: [
          Button(
            onTap: (_) => _run(),
            style: const .new(
              height: 36,
              padding: .symmetric(horizontal: 18),
              borderRadius: .all(.circular(18)),
              bgColor: .new(0xff087565),
              color: .new(0xffffffff),
              onFocus: .new(
                outline: .new(
                  outlineWidth: 2,
                  outlineOffset: 2,
                  outlineColor: .new(0xff087565),
                ),
              ),
              onTap: .new(bgColor: .new(0xff055348)),
            ),
            child: '开始测试',
          ),
          Flexible(
            child: Stack(
              children: [
                // 测量区位于结果表下方，不参与点击、读屏或 Tab 导航。
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: Div(
                      style: const .new(
                        pointerEvents: .ignore,
                        fontSize: 15,
                        lineHeight: 1.2,
                      ),
                      child: ExcludeFocusTraversal(child: _samples()),
                    ),
                  ),
                ),
                Div(
                  style: const .new(
                    bgColor: .new(0xffffffff),
                    color: .new(0xff202124),
                    onDark: .new(
                      bgColor: .new(0xff202124),
                      color: .new(0xffffffff),
                    ),
                  ),
                  child: Scroll.single(child: _results()),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// 样本在表格背后正常布局和绘制，不替换表格，也不改变它的尺寸。
  Widget _samples() => MediaQuery.withNoTextScaling(
    child: Scroll.single(
      primary: false,
      child: Center(
        child: ValueListenableBuilder<Widget>(
          key: const ValueKey('mount-samples'),
          valueListenable: _content,
          builder: (_, content, _) => content,
        ),
      ),
    ),
  );

  /// 表格始终显示，全部场景测完后一次更新读数。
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
        difference == null
            ? '—'
            : '${difference > 0 ? '+' : ''}${difference.toStringAsFixed(1)}%',
      ]);
    }
    return Column(
      key: const ValueKey('mount-results'),
      children: [
        for (final (index, row) in rows.indexed)
          Div(
            style: .new(
              bgColor: index == 0 ? const .new(0x1a087565) : null,
              border: index == 0
                  ? null
                  : const .only(borderTop: .new(borderColor: .new(0x33888888))),
              fontWeight: index == 0 ? .w600 : .normal,
            ),
            child: Row(
              children: [
                for (final (column, value) in row.indexed)
                  Expanded(
                    flex: switch (column) {
                      0 => 7,
                      3 => 8,
                      _ => 10,
                    },
                    child: Padding(
                      padding: const .all(4),
                      child: FittedBox(fit: .scaleDown, child: Text(value)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
