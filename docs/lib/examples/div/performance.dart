import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, Positioned, Scroll, Stack, Text;
import 'package:core_widgets/flutter_widgets.dart';
// 与仓库里的 toggle_test 使用同一个空占位，不在示例中复制渲染对象。
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:core_widgets/style.dart' show ResolvedStyle;
// 测量区和对照组使用 Flutter 原件，不把额外的 Div 算入样本。
import 'package:flutter/widgets.dart'
    as baseline
    show ColoredBox, DecoratedBox, Text;

typedef _RowData = ({
  double width,
  double height,
  Color color,
  String text,
  String label,
});
typedef _RowBuilder = Widget Function(_RowData);
typedef _Case = ({String name, _RowBuilder flutter, _RowBuilder div});

/// 对照 Flutter 基础组件与 Div 从构造 100 行到挂载首帧结束的耗时。
class PerformanceExample extends StatefulWidget {
  const PerformanceExample({super.key});

  @override
  State<PerformanceExample> createState() => _PerformanceExampleState();
}

class _PerformanceExampleState extends State<PerformanceExample> {
  // #region buttons
  /// 只对比按钮外观。Flutter 用 Center 居中，Div 直接设置 alignment。
  static Widget _button(_RowData row, {required bool div}) {
    final size = Size(112, 44);
    final padding = EdgeInsets.symmetric(horizontal: 16, vertical: 8);
    final radius = BorderRadius.circular(8);
    if (div) {
      return Div(
        style: .new(
          width: size.width,
          height: size.height,
          padding: padding,
          alignment: .center,
          borderRadius: radius,
          bgColor: row.color,
          color: .new(0xffffffff),
          fontSize: 14,
          fontWeight: .w600,
          lineHeight: 1.2,
          maxLines: 1,
        ),
        child: row.label,
      );
    }
    return SizedBox.fromSize(
      size: size,
      child: baseline.DecoratedBox(
        decoration: BoxDecoration(color: row.color, borderRadius: radius),
        child: Padding(
          padding: padding,
          child: Center(
            child: baseline.Text(
              row.label,
              style: .new(
                inherit: false,
                color: .new(0xffffffff),
                fontSize: 14,
                fontWeight: .w600,
                height: 1.2,
              ),
              maxLines: 1,
            ),
          ),
        ),
      ),
    );
  }
  // #endregion buttons

  // #region rows
  // 只保存行构建函数，不保存样本 Widget 或 Style。
  static final _cases = <_Case>[
    (
      name: 'SizedBox',
      flutter: (row) => SizedBox(width: row.width, height: row.height),
      div: (row) => Div(
        style: .new(width: row.width, height: row.height),
      ),
    ),
    (
      name: 'ColoredBox',
      flutter: (row) => SizedBox(
        width: row.width,
        height: row.height,
        child: baseline.ColoredBox(color: row.color),
      ),
      div: (row) => Div(
        style: .new(width: row.width, height: row.height, bgColor: row.color),
      ),
    ),
    (
      name: 'Text',
      flutter: (row) => baseline.Text(
        row.text,
        style: ResolvedStyle.initialTextStyle.copyWith(
          inherit: false,
          color: row.color,
        ),
        textScaler: .noScaling,
        maxLines: 1,
      ),
      div: (row) => Div(
        child: row.text,
        style: .new(color: row.color, maxLines: 1),
      ),
    ),
    (
      name: 'Button',
      flutter: (row) => _button(row, div: false),
      div: (row) => _button(row, div: true),
    ),
  ];
  // #endregion rows

  final _content = ValueNotifier<Widget>(EmptyWidget.instance);
  bool _running = false;
  int _nextId = 0;
  Map<_RowBuilder, int> _times = const {};

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  // #region measure
  /// 两组共用本轮原始数据。每项等上一项卸载后，再计时构造并挂载 100 行。
  Future<void> _run() async {
    if (_running) return;
    _running = true;
    final binding = WidgetsBinding.instance;
    final times = <_RowBuilder, int>{};
    final data = List<_RowData>.generate(100, (_) {
      final id = _nextId++;
      return (
        width: 48.0 + id % 16,
        height: 8.0 + id % 3,
        color: .fromARGB(255, id % 128, 102, 204),
        text: '订单 #${id + 1}',
        label: '确认${id + 1}',
      );
    });
    final targets = [
      for (final pair in _cases) ...[pair.flutter, pair.div],
    ];

    for (final buildRow in targets) {
      _content.value = EmptyWidget.instance;
      await binding.endOfFrame;
      if (!mounted) return;

      final watch = Stopwatch();
      binding.scheduleFrameCallback((_) {
        if (!mounted) return;
        watch.start();
        _content.value = Column(
          children: [for (final row in data) buildRow(row)],
        );
      });
      binding.addPostFrameCallback((_) => watch.stop());
      await binding.endOfFrame;
      if (!mounted) return;
      times[buildRow] = watch.elapsedMicroseconds;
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
                    child: IgnorePointer(
                      child: Div(
                        style: const .new(fontSize: 15, lineHeight: 1.2),
                        child: ExcludeFocusTraversal(child: _samples()),
                      ),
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
        // 常驻 Div 直接监听内容切换，样本行不必向上查到 Scroll。
        child: Div(key: const ValueKey('mount-samples'), child: _content),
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
