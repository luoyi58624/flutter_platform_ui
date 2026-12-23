import 'package:base_ui/base_ui.dart';

import '../commons/shortcuts/index.dart';
import 'example_page.dart';

/// 三种入口共用的目标页，返回时回到发起跳转的页面。
class ShortcutTestPage extends StatelessWidget {
  const ShortcutTestPage({super.key});

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '快捷键测试',
    child: ElView(
      style: const ElStyle(bgColor: Color(0xfff5f7fb), alignment: Alignment.center),
      child: ElScroll.single(
        padding: const EdgeInsets.all(24),
        child: Column(
          spacing: 16,
          children: [
            ElView(
              style: const ElStyle(
                bgColor: Color(0xffffffff),
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                border: ElBorder.all(borderColor: Color(0xffd5deed)),
                borderRadius: BorderRadius.all(Radius.circular(12)),
                fontSize: 30,
                fontWeight: .w600,
                color: Color(0xff2861dd),
              ),
              child: AppShortcuts.openTestKey.label,
            ),
            const ElView(
              style: ElStyle(fontSize: 20, fontWeight: .w600),
              child: '已打开测试页面',
            ),
            ElView(
              style: const ElStyle(fontSize: 14, color: Color(0xff65738b), textAlign: TextAlign.center),
              child:
                  '按 ${AppShortcuts.backKey.label} 后退，再按 ${AppShortcuts.forwardKey.label} 前进。\n'
                  '也可以在「右键菜单」示例中点击「后退」或「前进」。',
            ),
          ],
        ),
      ),
    ),
  );
}
