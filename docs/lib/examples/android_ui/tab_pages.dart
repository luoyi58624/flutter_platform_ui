import 'package:android_ui/android_ui.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show PageView;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import 'start.dart' show AndroidStartExample;

/// Tap a tab, scroll the strip or drag the page.
@Preview(name: 'Linked pages', group: 'Material 3', size: .new(520, 252))
Widget m3TabPages() =>
    const AndroidStartExample(version: .m3, child: TabPages());

/// A single driver links the strip to the viewport, including fractional pages.
class const TabPages({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final scroll = ScrollConfiguration.of(context);
    const stations = [
      'Discover',
      'City walks',
      'Forest',
      'Coffee shop',
      'By the sea',
      'Road trip',
      'Rain',
      'Campfire',
      'After dark',
    ];
    final pages = useMemoized(() => PageDriver(initialPage: 2));
    useEffect(() => pages.dispose, [pages]);

    return ScrollConfiguration(
      behavior: scroll.copyWith(dragDevices: {...scroll.dragDevices, .mouse}),
      child: Column(
        mainAxisSize: .min,
        children: [
          AndroidTabs<String>(
            controller: pages,
            equalWidth: false,
            centerActive: true,
            showArrows: true,
            tabs: [for (final name in stations) .new(value: name, label: name)],
          ),
          SizedBox(
            height: 140,
            child: PageView.builder(
              controller: pages,
              itemCount: stations.length,
              itemBuilder: (_, i) => Div(
                style: .new(
                  alignment: .center,
                  fontSize: 22,
                  color: const .new(0xff20212f),
                  bgColor: i.isEven
                      ? const .new(0xffd9f4ef)
                      : const .new(0xffe9e0ff),
                ),
                child: '${i + 1} / ${stations[i]}',
              ),
            ),
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
