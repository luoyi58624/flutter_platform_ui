import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Switch pages with top and bottom bars.
class M2NavigationExample extends StatefulWidget {
  const M2NavigationExample({super.key});

  @override
  State<M2NavigationExample> createState() => _M2NavigationExampleState();
}

class _M2NavigationExampleState extends State<M2NavigationExample> {
  int index = 0;

  @override
  Widget build(BuildContext context) => M2Scaffold(
    appBar: M2AppBar(
      title: index == 0 ? 'Inbox' : 'Starred',
      ignoreStatusBar: true,
      actions: [
        M2MoreButton(
          builder: (context) => M2ListTile(
            title: 'Inbox',
            onTap: (_) {
              Popup.of(context).close();
              setState(() => index = 0);
            },
          ),
        ),
      ],
    ),
    body: Center(
      child: Text(index == 0 ? '3 unread messages' : 'No stars yet'),
    ),
    footer: M2BottomTabBar(
      selectedIndex: index,
      onChanged: (i) => setState(() => index = i),
      children: const [
        .new(icon: Icons.mail, label: 'Mail'),
        .new(icon: Icons.star, label: 'Star'),
      ],
    ),
  );
}
