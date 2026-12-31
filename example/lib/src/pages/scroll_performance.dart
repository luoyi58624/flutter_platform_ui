import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart' show Div, NoScrollbar, Positioned, Scroll, Stack, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widgets.dart' as baseline show ListView;

import 'example_page.dart';

/// 左右独立滚动。性能图记录整帧耗时，比较时一次只滚动一侧。
class ScrollPerformancePage extends StatefulWidget {
  const ScrollPerformancePage({super.key});

  @override
  State<ScrollPerformancePage> createState() => _ScrollPerformancePageState();
}

class _ScrollPerformancePageState extends State<ScrollPerformancePage> {
  bool _monitor = false;

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '滚动性能对比',
    trailing: Switch(
      value: _monitor,
      onChanged: (value) => setState(() => _monitor = value),
      style: const .new(cursor: SystemMouseCursors.click, padding: .symmetric(vertical: 8)),
      labelBuilder: (track) => Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          const Div(child: '性能监控'),
          track,
        ],
      ),
      builder: (_, _) => Div(
        style: .new(
          width: 40,
          height: 24,
          padding: const .all(3),
          borderRadius: .circular(12),
          alignment: _monitor ? .centerRight : .centerLeft,
          bgColor: _monitor ? const .new(0xff2861dd) : const .new(0xffa4afc2),
        ),
        child: const Div(
          style: .new(width: 18, height: 18, borderRadius: .all(.circular(9)), bgColor: .new(0xffffffff)),
        ),
      ),
    ),
    child: Stack(
      fit: .expand,
      children: [
        const _Lists(),
        // 切换监控不改变视口高度，也不拦截列表拖动。
        if (_monitor)
          Positioned(left: 0, right: 0, bottom: 0, child: IgnorePointer(child: PerformanceOverlay.allEnabled())),
      ],
    ),
  );
}

class _Lists extends StatelessWidget {
  const _Lists();

  static const _count = 100000;
  static const _extent = 48.0;
  static const ScrollCacheExtent _cache = .pixels(250);

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: behavior.copyWith(scrollbars: false, dragDevices: {...behavior.dragDevices, .mouse}),
      child: Row(
        crossAxisAlignment: .stretch,
        children: [
          _column(
            'Scroll',
            const Scroll(
              primary: false,
              scrollbar: NoScrollbar(),
              children: [
                VirtualList.builder(
                  itemCount: _count,
                  itemExtent: _extent,
                  scrollCacheExtent: _cache,
                  itemBuilder: _item,
                ),
              ],
            ),
          ),
          const Div(style: .new(width: 1, bgColor: .new(0xffdce2ec))),
          _column(
            'ListView',
            baseline.ListView.builder(
              primary: false,
              padding: .zero,
              itemCount: _count,
              itemExtent: _extent,
              scrollCacheExtent: _cache,
              itemBuilder: _item,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _column(String title, Widget list) => Expanded(
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        Div(
          style: const .new(height: 40, alignment: .center, fontWeight: .w600, bgColor: .new(0xffedf3ff)),
          child: title,
        ),
        Expanded(child: list),
      ],
    ),
  );

  static Widget _item(BuildContext context, int index) => Div(
    style: .new(alignment: .center, bgColor: index.isEven ? const .new(0xffffffff) : const .new(0xfff5f7fa)),
    child: '第 ${index + 1} 行',
  );
}
