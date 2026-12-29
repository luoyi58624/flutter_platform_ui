import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Scroll, Text;
import 'package:core_widgets/flutter_widgets.dart';
// Reuse the empty placeholder from the benchmark.
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:flutter/widget_previews.dart' show Preview;
// Use SDK widgets to keep extra Divs out of the sample.
import 'package:flutter/widgets.dart'
    as baseline
    show
        ColoredBox,
        DecoratedBox,
        IgnorePointer,
        Positioned,
        Stack,
        Text,
        TextStyle;

import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useRef, useState, useValueNotifier;

/// Mount 100 rows.
@Preview(name: 'Mount 100 rows', group: 'Div', size: .new(640, 256))
Widget divPerformance() => const PerformanceExample();

typedef _RowData = ({
  double width,
  double height,
  Color color,
  String text,
  String label,
});
typedef _RowBuilder = Widget Function(_RowData);
typedef _Case = ({String name, _RowBuilder flutter, _RowBuilder div});

/// Measure the first frame of 100 rows including construction.
class PerformanceExample extends HookWidget {
  const PerformanceExample({super.key});

  // #region buttons
  /// Compare appearance only. Flutter uses Center, Div uses alignment.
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
  // Store builders, not sample widgets or styles.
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
        style: baseline.TextStyle(color: row.color),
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

  @override
  Widget build(BuildContext context) {
    // #region measure
    final content = useValueNotifier<Widget>(EmptyWidget.instance);
    final running = useRef(false);
    final nextId = useRef(0);
    final results = useState<Map<_RowBuilder, int>>(const {});

    // Unmount the last sample before measuring the next set of 100 rows.
    Future<void> run() async {
      if (running.value) return;
      running.value = true;
      final binding = WidgetsBinding.instance;
      final times = <_RowBuilder, int>{};
      final data = List<_RowData>.generate(100, (_) {
        final id = nextId.value++;
        return (
          width: 48.0 + id % 16,
          height: 8.0 + id % 3,
          color: .fromARGB(255, id % 128, 102, 204),
          text: 'Order #${id + 1}',
          label: 'OK${id + 1}',
        );
      });
      final targets = [
        for (final pair in _cases) ...[pair.flutter, pair.div],
      ];

      for (final buildRow in targets) {
        content.value = EmptyWidget.instance;
        await binding.endOfFrame;
        if (!context.mounted) return;

        final watch = Stopwatch();
        binding.scheduleFrameCallback((_) {
          if (!context.mounted) return;
          watch.start();
          content.value = Column(
            children: [for (final row in data) buildRow(row)],
          );
        });
        binding.addPostFrameCallback((_) => watch.stop());
        await binding.endOfFrame;
        if (!context.mounted) return;
        times[buildRow] = watch.elapsedMicroseconds;
      }

      content.value = EmptyWidget.instance;
      results.value = times;
      running.value = false;
    }
    // #endregion measure

    return Center(
      child: Div(
        style: const .new(maxWidth: 480),
        child: Column(
          spacing: 6,
          children: [
            Button(
              onTap: (_) => run(),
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
              child: 'Run',
            ),
            Flexible(
              child: baseline.Stack(
                children: [
                  // Exclude the hidden sample from input, semantics and traversal.
                  baseline.Positioned.fill(
                    child: ExcludeSemantics(
                      child: baseline.IgnorePointer(
                        child: Div(
                          style: const .new(fontSize: 15, lineHeight: 1.2),
                          child: ExcludeFocusTraversal(
                            child: _samples(content),
                          ),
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
                    child: Scroll(children: [_results(results.value)]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Lay out and paint samples behind the results without resizing them.
  Widget _samples(ValueNotifier<Widget> content) =>
      MediaQuery.withNoTextScaling(
        child: Scroll(
          primary: false,
          children: [
            Center(
              // Listen for sample changes without walking up to Scroll.
              child: Div(key: const ValueKey('mount-samples'), child: content),
            ),
          ],
        ),
      );

  /// Publish all readings together.
  Widget _results(Map<_RowBuilder, int> times) {
    final rows = [
      ['Case', 'Flutter', 'Div', 'Diff'],
    ];
    for (final pair in _cases) {
      final flutter = times[pair.flutter];
      final div = times[pair.div];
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
