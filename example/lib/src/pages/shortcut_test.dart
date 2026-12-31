import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../commons/shortcuts/index.dart';
import 'example_page.dart';

/// 三种入口共用的目标页，返回时回到发起跳转的页面。
class ShortcutTestPage extends StatelessWidget {
  const ShortcutTestPage({super.key});

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '快捷键测试',
    child: Div(
      style: const Style(bgColor: Color(0xfff5f7fb), alignment: Alignment.center),
      child: Scroll(
        children: [
          Padding(
            padding: const .all(24),
            child: Column(
              spacing: 16,
              children: [
                Div(
                  style: const .new(
                    bgColor: .new(0xffffffff),
                    padding: .symmetric(horizontal: 24, vertical: 12),
                    border: .all(borderColor: .new(0xffd5deed)),
                    borderRadius: .all(Radius.circular(12)),
                    fontSize: 30,
                    fontWeight: .w600,
                    color: .new(0xff2861dd),
                  ),
                  child: AppShortcuts.openTestKey.label,
                ),
                const Div(
                  style: .new(fontSize: 20, fontWeight: .w600),
                  child: '已打开测试页面',
                ),
                Div(
                  style: const .new(fontSize: 14, color: .new(0xff65738b), textAlign: .center),
                  child:
                      '按 ${AppShortcuts.backKey.label} 后退，再按 ${AppShortcuts.forwardKey.label} 前进。\n'
                      '也可以在「右键菜单」示例中点击「后退」或「前进」。',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
