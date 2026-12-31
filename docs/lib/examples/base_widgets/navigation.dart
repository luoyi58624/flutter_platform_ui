import 'package:core_widgets/base_widgets.dart'
    show AppBar, BottomTabBar, Scaffold;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Scaffold with a top bar and bottom navigation.
@Preview(
  name: 'Scaffold with a top bar and bottom navigation',
  group: 'Base widgets',
  size: .new(640, 312),
)
Widget baseNavigation() => const CoreExample(child: BaseNavigationExample());

/// Scaffold with a top bar and bottom navigation.
class const BaseNavigationExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final index = useState(0);

    return SizedBox(
      width: 380,
      height: 238,
      child: TabScaffold(
        labels: const ['Mail', 'Saved', 'More'],
        index: index.value,
        disabledIndex: 2,
        onChanged: (next) => index.value = next,
        body: Center(
          child: Div(
            style: const .new(fontSize: 18),
            child: index.value == 0 ? '3 new messages' : 'Nothing saved',
          ),
        ),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Keep the title and footer in sync with the current page.
class const TabScaffold({
  super.key,
  required final List<String> labels,
  required final int index,
  final int? disabledIndex,
  required final ValueChanged<int> onChanged,
  required final Widget body,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
    style: const .new(bgColor: .new(0xfff3f7f9), color: .new(0xff234750)),
    appBar: AppBar(
      ignoreStatusBar: true,
      style: const .new(
        height: 48,
        alignment: .centerLeft,
        padding: .symmetric(horizontal: 14),
        bgColor: .new(0xff0c615a),
        color: .new(0xffffffff),
      ),
      child: Div(child: labels[index]),
    ),
    body: body,
    footer: BottomTabBar(
      selectedIndex: index,
      onChanged: onChanged,
      itemStyle: const .new(
        onSelected: .new(
          bgColor: .new(0xffcdeee7),
          color: .new(0xff075b50),
          fontWeight: .w700,
        ),
        onDisabled: .new(opacity: .4),
      ),
      children: [
        for (final (i, label) in labels.indexed)
          .new(icon: null, label: label, enabled: i != disabledIndex),
      ],
    ),
  );
}
// #endregion implementation
