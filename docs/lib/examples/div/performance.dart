import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
// 与仓库里的 toggle_test 使用同一个空占位，不在示例中复制渲染对象。
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:core_widgets/style.dart' show ResolvedStyle;
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show FilledButton, Material, Theme;

/// 点击后对照 Flutter 与 Div、Button 的 100 行挂载耗时，完成后可手动复测。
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
  static const _text = TextStyle(color: .new(0xffffffff), fontSize: 14, fontWeight: .w600, height: 1.2);

  // Button 声明 onTap 后会参与焦点遍历并提供按钮语义，Flutter 侧也挂载对应节点。
  static final _flutterButton = Semantics(
    container: true,
    button: true,
    enabled: true,
    child: Focus(
      child: GestureDetector(
        behavior: .opaque,
        onTap: () {},
        child: SizedBox.fromSize(
          size: _size,
          child: const DecoratedBox(
            decoration: BoxDecoration(color: _background, borderRadius: _radius),
            child: Padding(
              padding: _padding,
              child: Center(child: Text(_label, style: _text, maxLines: 1)),
            ),
          ),
        ),
      ),
    ),
  );

  static final _button = Button(
    onTap: (_) {},
    style: .new(
      width: _size.width,
      height: _size.height,
      padding: _padding,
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
    const (name: '宽高', flutter: SizedBox(width: 48, height: 8), div: Div(style: .new(width: 48, height: 8))),
    const (
      name: '背景色',
      flutter: SizedBox(width: 48, height: 8, child: ColoredBox(color: _blue)),
      div: Div(style: .new(width: 48, height: 8, bgColor: _blue)),
    ),
    const (
      name: '文字',
      flutter: Text('Ag', style: ResolvedStyle.initialTextStyle, textScaler: .noScaling, maxLines: 1),
      div: Div(child: 'Ag', style: .new(maxLines: 1)),
    ),
    (name: '按钮', flutter: _flutterButton, div: _button),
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
                    // 样本仍然挂载焦点节点，但 Tab 不应跳到表格背后的按钮。
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: IgnorePointer(child: ExcludeFocusTraversal(child: _samples())),
                      ),
                    ),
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

  /// 表格始终显示，全部场景测完后一次更新读数。
  Widget _results() {
    final rows = [
      ['场景', 'Flutter', 'Div / Button', '耗时差'],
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
