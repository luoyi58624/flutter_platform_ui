import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import 'action.dart';

/// Pull to refresh.
@Preview(name: 'Pull to refresh', group: 'Scroll', size: .new(640, 308))
Widget scrollRefresh() => const ScrollRefresh();

class const ScrollRefresh({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region refresh
    final key = useMemoized(GlobalKey<ScrollState>.new);
    final count = useState(0);

    Future<void> update() async {
      await Future<void>.delayed(const .new(milliseconds: 600));
      if (context.mounted) count.value++;
    }
    // #endregion refresh

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region usage
        Jump(label: 'Refresh', run: () => key.currentState?.showRefresh()),
        SizedBox(
          height: 176,
          child: Scroll(
            key: key,
            onRefresh: update,
            spacing: 6,
            children: <Widget>[
              for (var i = 0; i <= count.value; i++)
                Div(
                  style: const .new(
                    height: 48,
                    alignment: .center,
                    bgColor: .new(0xffd8f5ed),
                    color: .new(0xff086457),
                  ),
                  child: i == count.value
                      ? 'First post'
                      : 'New post ${count.value - i}',
                ),
            ],
          ),
        ),
        // #endregion usage
      ],
    );
  }
}
