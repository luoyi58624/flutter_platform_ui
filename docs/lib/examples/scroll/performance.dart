import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, NoScrollbar, Scroll, ScrollDriver, VirtualGrid, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/scheduler.dart' show Ticker;
// Only the Flutter baseline and the shared item use unfiltered SDK widgets.
import 'package:flutter/widgets.dart'
    as baseline
    show DecoratedBox, GridView, ListView, Text;

/// Measure one viewport at a time so the two builds never share a sample.
class ScrollPerformance extends StatefulWidget {
  /// Compare ListView and VirtualList with a known row height.
  const ScrollPerformance.list({super.key}) : _grid = false;

  /// Compare GridView and VirtualGrid with two columns and a fixed row height.
  const ScrollPerformance.grid({super.key}) : _grid = true;

  final bool _grid;

  @override
  State<ScrollPerformance> createState() => _PerformanceState();
}

enum _Side { flutter, scroll }

class _PerformanceState extends State<ScrollPerformance>
    with SingleTickerProviderStateMixin {
  static const _count = 100000;
  static const _extent = 48.0;
  final _flutter = ScrollController(keepScrollOffset: false);
  final _scroll = ScrollDriver(keepOffset: false);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    if (_ticker.isActive) {
      // The other preview may still be mounted. Unlock it after tree teardown.
      WidgetsBinding.instance.addPostFrameCallback((_) => _busy.value = false);
    }
    _ticker.dispose();
    _flutter.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // #region measure
  static const _warmup = 12;
  static const _frames = 96;
  static const _step = 12.0;

  /// The web previews share a frame scheduler. Do not benchmark both at once.
  static final _busy = ValueNotifier(false);
  final _watch = Stopwatch();
  final _samples = <int>[];
  final _results = <_Side, _Result>{};
  _Side? _active;
  int _frame = 0;

  /// Reset both views, even if the user scrolled manually before this run.
  void _run() {
    if (_busy.value) return;
    _flutter.jumpTo(0);
    _scroll.jumpTo(0);
    _results.clear();
    _active = .flutter;
    _busy.value = true;
    _ticker.start();
  }

  /// Time the UI work from jumpTo through paint submission, not the vsync wait.
  void _tick(Duration elapsed) {
    final offset = ++_frame * _step;
    _watch
      ..reset()
      ..start();
    if (_active == .flutter) {
      _flutter.jumpTo(offset);
    } else {
      _scroll.jumpTo(offset);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watch.stop();
      if (!mounted || _frame <= _warmup) return;
      _samples.add(_watch.elapsedMicroseconds);
      if (_samples.length < _frames) return;

      // Publish between runs, never rebuild the results during sampling.
      _results[_active!] = _Result(_samples);
      _samples.clear();
      _frame = 0;
      if (_active == .flutter) {
        setState(() => _active = .scroll);
      } else {
        _ticker.stop();
        _active = null;
        _busy.value = false;
      }
    });
  }
  // #endregion measure

  // #region views
  /// Both viewports use the same Flutter item builder.
  Widget _item(BuildContext context, int index) {
    const colors = <Color>[
      .new(0xffdef4ed),
      .new(0xffe4edfc),
      .new(0xfff5ecda),
    ];
    return Padding(
      padding: const .all(2),
      child: baseline.DecoratedBox(
        decoration: BoxDecoration(
          color: colors[index % colors.length],
          borderRadius: .circular(6),
        ),
        child: Center(
          child: baseline.Text(
            widget._grid ? '#${index + 1}' : 'Row ${index + 1}',
            maxLines: 1,
            style: const .new(
              inherit: false,
              fontSize: 14,
              color: .new(0xff21433f),
              fontWeight: .w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _flutterView() => widget._grid
      ? baseline.GridView.builder(
          controller: _flutter,
          padding: .zero,
          scrollCacheExtent: const .pixels(250),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: _extent,
          ),
          itemCount: _count,
          itemBuilder: _item,
        )
      : baseline.ListView.builder(
          controller: _flutter,
          padding: .zero,
          scrollCacheExtent: const .pixels(250),
          itemExtent: _extent,
          itemCount: _count,
          itemBuilder: _item,
        );

  Widget _scrollView() => Scroll.virtual(
    controller: _scroll,
    scrollbar: const NoScrollbar(),
    scrollCacheExtent: const .pixels(250),
    segments: [
      if (widget._grid)
        VirtualGrid.builder(
          crossAxisCount: 2,
          mainAxisExtent: _extent,
          itemCount: _count,
          itemBuilder: _item,
        )
      else
        VirtualList.builder(
          itemExtent: _extent,
          itemCount: _count,
          itemBuilder: _item,
        ),
    ],
  );
  // #endregion views

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _busy,
    builder: (context, busy, _) => _demo(busy),
  );

  Widget _demo(bool busy) => Center(
    child: Div(
      style: const .new(
        maxWidth: 560,
        fontSize: 14,
        lineHeight: 1.2,
        color: .new(0xff202124),
        onDark: .new(color: .new(0xfff1f1f1)),
      ),
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          _button(busy),
          Flexible(
            child: IgnorePointer(
              ignoring: busy,
              child: ScrollConfiguration(
                behavior: const ScrollBehavior().copyWith(scrollbars: false),
                child: Row(
                  spacing: 12,
                  children: [
                    _panel(
                      widget._grid ? 'GridView' : 'ListView',
                      _flutterView(),
                    ),
                    _panel(
                      widget._grid ? 'VirtualGrid' : 'VirtualList',
                      _scrollView(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _table(),
        ],
      ),
    ),
  );

  Widget _button(bool busy) => Button(
    onTap: (_) => _run(),
    disabled: busy,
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
      onDisabled: .new(bgColor: .new(0xffe0efec), color: .new(0xff07594c)),
    ),
    child: switch (_active) {
      .flutter => '1/2 · Flutter',
      .scroll => '2/2 · Scroll',
      null => busy ? 'Wait' : 'Run',
    },
  );

  Widget _panel(String title, Widget view) => Expanded(
    child: Column(
      mainAxisSize: .min,
      spacing: 6,
      children: [
        FittedBox(
          fit: .scaleDown,
          child: Div(
            style: const .new(fontWeight: .w600),
            child: title,
          ),
        ),
        Flexible(child: SizedBox(height: 192, child: view)),
      ],
    ),
  );

  Widget _table() {
    final left = _results[_Side.flutter];
    final right = _results[_Side.scroll];
    final rows = [
      ['UI time', 'Flutter', 'Scroll'],
      ['Frames', left?.count, right?.count],
      ['Min', left?.min, right?.min],
      ['Avg', left?.average, right?.average],
      ['Max', left?.max, right?.max],
    ];
    return Column(
      mainAxisSize: .min,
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
                for (final value in row)
                  Expanded(
                    child: Padding(
                      padding: const .all(5),
                      child: FittedBox(
                        fit: .scaleDown,
                        child: Div(child: value ?? '—'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Average the raw microsecond samples before rounding for display.
class _Result {
  _Result(List<int> samples)
    : count = samples.length.toString(),
      min = _ms(samples.reduce(math.min)),
      average = _ms(samples.reduce((a, b) => a + b) / samples.length),
      max = _ms(samples.reduce(math.max));

  static String _ms(num us) => '${(us / 1000).toStringAsFixed(3)} ms';

  final String count, min, average, max;
}
