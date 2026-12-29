import 'package:core_widgets/cores.dart' show ComponentProvider, Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import 'action.dart';

class const ScrollRefresh({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region refresh
    final components = ComponentProvider.of(context);
    final refresher = useMemoized(() => components.refresherBuilder(context), [
      components,
    ]);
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
        Jump(label: 'Refresh', run: refresher.show),
        // #region usage
        SizedBox(
          height: 176,
          child: Scroll(
            refresher: refresher,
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
