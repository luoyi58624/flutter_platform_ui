import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 切换画廊的 Material 版本时，当前页和收藏状态都留在同一棵组件树中。
class NavigationExample extends StatefulWidget {
  const NavigationExample({super.key});

  @override
  State<NavigationExample> createState() => _NavigationExampleState();
}

class _NavigationExampleState extends State<NavigationExample> {
  int _index = 0;
  bool _saved = false;

  @override
  Widget build(BuildContext context) => MyCard(
    title: '顶栏与底部导航',
    inset: false,
    child: Column(
      mainAxisSize: .min,
      children: [
        AndroidAppBar(
          ignoreStatusBar: true,
          automaticallyImplyLeading: false,
          title: const ['正在收听', '我的收藏', '最近播放'][_index],
          actions: [
            AndroidIconButton(
              icon: _saved ? Icons.favorite : Icons.favorite_border,
              tooltip: _saved ? '取消收藏' : '收藏节目',
              onTap: (_) => setState(() => _saved = !_saved),
            ),
          ],
        ),
        Padding(
          padding: const .symmetric(vertical: 32),
          child: _index == 1 && !_saved
              ? const AndroidListTile(leading: Icons.favorite_border, title: '暂无收藏', subtitle: '点击顶栏爱心收藏节目')
              : const AndroidListTile(leading: Icons.headphones, title: '漫步湖畔', subtitle: '城市声音 · 第 8 期'),
        ),
        AndroidBottomTabBar(
          selectedIndex: _index,
          onChanged: (next) => setState(() => _index = next),
          children: const [
            .new(icon: Icons.play_circle_outline, selectedIcon: Icons.play_circle, label: '收听'),
            .new(icon: Icons.favorite_border, selectedIcon: Icons.favorite, label: '收藏'),
            .new(icon: Icons.history, label: '最近'),
          ],
        ),
      ],
    ),
  );
}
