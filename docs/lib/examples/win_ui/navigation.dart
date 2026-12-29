import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Adapt the sidebar and view account details.
class WinNavigationExample extends StatefulWidget {
  const WinNavigationExample({super.key});

  @override
  State<WinNavigationExample> createState() => _WinNavigationExampleState();
}

class _WinNavigationExampleState extends State<WinNavigationExample> {
  String page = 'Profile';

  @override
  Widget build(BuildContext context) => WinNavigationView<String>(
    value: page,
    paneWidth: 170,
    collapseAt: 420,
    onChanged: (v) => setState(() => page = v),
    items: const [
      .new(value: 'Profile', title: 'Profile', icon: WinIcon(.person)),
      .new(
        value: 'Alerts',
        title: 'Alerts',
        icon: WinIcon(.bell),
        badge: WinBadge(count: 3),
      ),
    ],
    child: Center(
      child: page == 'Profile'
          ? WinNavigationTile(
              title: 'Lin',
              description: 'View alerts',
              icon: const WinPersonPicture(name: 'Lin'),
              onPressed: () => setState(() => page = 'Alerts'),
            )
          : const WinTextBlock('3 unread alerts'),
    ),
  );
}
