import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 自适应侧栏与账户信息。
class WinNavigationExample extends StatefulWidget {
  const WinNavigationExample({super.key});

  @override
  State<WinNavigationExample> createState() => _WinNavigationExampleState();
}

class _WinNavigationExampleState extends State<WinNavigationExample> {
  String page = '账户';

  @override
  Widget build(BuildContext context) => WinNavigationView<String>(
    value: page,
    paneWidth: 170,
    collapseAt: 420,
    onChanged: (v) => setState(() => page = v),
    items: const [
      .new(value: '账户', title: '账户', icon: WinIcon(.person)),
      .new(value: '通知', title: '通知', icon: WinIcon(.bell), badge: WinBadge(count: 3)),
    ],
    child: Center(
      child: page == '账户'
          ? WinNavigationTile(
              title: '小林',
              description: '查看未读通知',
              icon: const WinPersonPicture(name: '小林'),
              onPressed: () => setState(() => page = '通知'),
            )
          : const WinTextBlock('你有 3 条未读通知'),
    ),
  );
}
