import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, NoScrollbar, Scroll, ScrollState, VirtualGrid, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widget_previews.dart' show Preview;
// Only the Flutter baseline and the shared item use unfiltered SDK widgets.
import 'package:flutter/widgets.dart'
    as baseline
    show DecoratedBox, GridView, ListView, Text;

import 'package:flutter_hooks/flutter_hooks.dart'
    show
        HookWidget,
        useEffect,
        useMemoized,
        useRef,
        useScrollController,
        useSingleTickerProvider,
        useState,
        useValueListenable;

/// Compare ListView and VirtualList with the same fixed-height rows.
@Preview(
  name: 'List benchmark: 100,000 rows',
  group: 'Scroll',
  size: .new(640, 480),
)
Widget scrollListPerformance() => const ScrollPerformance.list();

/// Compare GridView and VirtualGrid with the same two-column layout.
@Preview(
  name: 'Grid benchmark: 100,000 items',
  group: 'Scroll',
  size: .new(640, 480),
)
Widget scrollGridPerformance() => const ScrollPerformance.grid();

enum _Side { flutter, scroll }

/// One UI frame from Flutter or Scroll, in microseconds. A null duration
/// marks a warm-up frame, which is not included in the results table.
typedef ScrollFrameObserver = void Function({
  required bool isFlutter,
  required int? elapsedUs,
});

/// Measure one viewport at a time so the two builds never share a sample.
class ScrollPerformance extends HookWidget {
  /// Compare ListView and VirtualList with a known row height.
  const ScrollPerformance.list({super.key, this.onFrame}) : _grid = false;

  /// Compare GridView and VirtualGrid with two columns and a fixed row height.
  const ScrollPerformance.grid({super.key, this.onFrame}) : _grid = true;

  /// Optional observer for the local benchmark, called after the timer stops.
  final ScrollFrameObserver? onFrame;

  final bool _grid;

  static const _count = 100000;
  static const _extent = 48.0;
  static const _warmup = 12;
  static const _frames = 96;
  static const _step = 12.0;

  // The two previews share a frame scheduler. Run only one at a time.
  static final _busy = ValueNotifier(false);

  @override
  Widget build(BuildContext context) {
    final flutter = useScrollController(keepScrollOffset: false);
    final scroll = useMemoized(GlobalKey<ScrollState>.new);

    // #region measure
    final busy = useValueListenable(_busy);
    final active = useState<_Side?>(null);
    final results = useMemoized(() => <_Side, _Result>{});
    final vsync = useSingleTickerProvider();
    final observer = useRef(onFrame)..value = onFrame;

    // Keep counters local to the ticker. Updating hooks per frame would
    // include the results table in the measurements.
    final ticker = useMemoized(() {
      final watch = Stopwatch();
      final samples = <int>[];
      var frame = 0;
      late final Ticker clock;
      clock = vsync.createTicker((_) {
        final offset = ++frame * _step;
        watch
          ..reset()
          ..start();
        if (active.value == .flutter) {
          flutter.jumpTo(offset);
        } else {
          scroll.currentState!.jumpTo(offset);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          watch.stop();
          if (!context.mounted) return;
          final us = frame <= _warmup ? null : watch.elapsedMicroseconds;
          observer.value?.call(
            isFlutter: active.value == .flutter,
            elapsedUs: us,
          );
          if (us == null) return;
          samples.add(us);
          if (samples.length < _frames) return;

          results[active.value!] = _Result(samples);
          samples.clear();
          frame = 0;
          if (active.value == .flutter) {
            active.value = .scroll;
          } else {
            clock.stop();
            active.value = null;
            _busy.value = false;
          }
        });
      });
      return clock;
    }, [vsync, flutter, scroll, active, results]);

    useEffect(() {
      return () {
        if (ticker.isActive) {
          // The sibling may still be mounted during tree teardown.
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _busy.value = false,
          );
        }
        ticker.dispose();
      };
    }, [ticker]);

    void run() {
      if (_busy.value) return;
      flutter.jumpTo(0);
      scroll.currentState!.jumpTo(0);
      results.clear();
      active.value = .flutter;
      _busy.value = true;
      ticker.start();
    }
    // #endregion measure

    return Center(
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
            _button(busy, active.value, run),
            Flexible(
              child: IgnorePointer(
                ignoring: busy,
                child: ScrollConfiguration(
                  behavior: const ScrollBehavior().copyWith(scrollbars: false),
                  child: Row(
                    spacing: 12,
                    children: [
                      _panel(
                        _grid ? 'GridView' : 'ListView',
                        _flutterView(flutter),
                      ),
                      _panel(
                        _grid ? 'VirtualGrid' : 'VirtualList',
                        _scrollView(scroll),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _table(results),
          ],
        ),
      ),
    );
  }

  /// Both viewports use the same Flutter item builder.
  // #region item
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
            _grid ? '#${index + 1}' : 'Row ${index + 1}',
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
  // #endregion item

  // #region baseline
  Widget _flutterView(ScrollController controller) => _grid
      ? baseline.GridView.builder(
          controller: controller,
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
          controller: controller,
          padding: .zero,
          scrollCacheExtent: const .pixels(250),
          itemExtent: _extent,
          itemCount: _count,
          itemBuilder: _item,
        );
  // #endregion baseline

  // #region scroll
  Widget _scrollView(GlobalKey<ScrollState> key) => Scroll(
    keepOffset: false,
    key: key,
    scrollbar: const NoScrollbar(),
    children: <Widget>[
      if (_grid)
        // #region grid
        VirtualGrid.builder(
          scrollCacheExtent: const .pixels(250),
          crossAxisCount: 2,
          mainAxisExtent: _extent,
          itemCount: _count,
          itemBuilder: _item,
        )
      // #endregion grid
      else
        // #region list
        VirtualList.builder(
          scrollCacheExtent: const .pixels(250),
          itemExtent: _extent,
          itemCount: _count,
          itemBuilder: _item,
        ),
      // #endregion list
    ],
  );
  // #endregion scroll

  Widget _button(bool busy, _Side? active, VoidCallback run) => Button(
    onTap: (_) => run(),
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
    child: switch (active) {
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

  Widget _table(Map<_Side, _Result> results) {
    final left = results[_Side.flutter];
    final right = results[_Side.scroll];
    final rows = [
      ['UI time', 'Flutter', 'Scroll'],
      ['Frames', left?.count, right?.count],
      ['Min', left?.min, right?.min],
      ['Avg', left?.average, right?.average],
      ['Max', left?.max, right?.max],
    ];
    return Column(
      key: const ValueKey('scroll-results'),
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
