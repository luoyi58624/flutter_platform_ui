import 'package:core_widgets/base_widgets.dart'
    show AppBar, BottomTabBar, Scaffold;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Scaffold with a top bar and bottom navigation.
class const BaseNavigationExample({super.key}) extends HookWidget {
  static const pages = ['Mail', 'Saved', 'More'];

  @override
  Widget build(BuildContext context) {
    final index = useState(0);

    return SizedBox(
      width: 380,
      height: 238,
      child: Scaffold(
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
          child: Div(child: pages[index.value]),
        ),
        body: Center(
          child: Div(
            style: const .new(fontSize: 18),
            child: index.value == 0 ? '3 new messages' : 'Nothing saved',
          ),
        ),
        footer: BottomTabBar(
          selectedIndex: index.value,
          onChanged: (v) => index.value = v,
          itemStyle: const .new(
            onSelected: .new(
              bgColor: .new(0xffcdeee7),
              color: .new(0xff075b50),
              fontWeight: .w700,
            ),
            onDisabled: .new(opacity: .4),
          ),
          children: [
            for (final (i, label) in pages.indexed)
              .new(icon: null, label: label, enabled: i != 2),
          ],
        ),
      ),
    );
  }
}
