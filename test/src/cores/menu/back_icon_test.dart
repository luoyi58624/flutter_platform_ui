import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

class _Mobile extends Components {
  const _Mobile();
  @override
  bool get isDesktop => false;
}

/// 用挂载次数验证父行移交及图标切换没有重建业务 State。
class _Kept extends StatefulWidget {
  const _Kept(this.label, this.onMount);
  final String label;
  final VoidCallback onMount;
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => Div(child: widget.label);
}

void main() {
  testWidgets('返回图标临时替换前缀并隐藏后缀，标题和两侧自定义槽位 State 始终只挂载一次', (tester) async {
    final mounts = [0, 0, 0];
    const back = IconData(0xe001);
    final title = _Kept('父项', () => mounts[0]++);
    final leading = _Kept('前', () => mounts[1]++);
    final trailing = _Kept('后', () => mounts[2]++);
    await tester.pumpWidget(
      ElTestApp(
        home: ComponentProvider(
          components: _Mobile(),
          child: Center(
            child: Menu(
              backIcon: back,
              style: MenuStyle(style: Style(width: 220), itemStyle: Style(minHeight: 48)),
              items: [
                MenuItem(
                  title: title,
                  leading: leading,
                  trailing: trailing,
                  shortcut: Shortcut.copy,
                  children: [MenuItem(title: '子项')],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final parent = find.byWidgetPredicate((w) => w is Div && w.child == '父项');
    final marker = find.byWidgetPredicate((w) => w is Div && w.child == back);
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(tester.getCenter(parent));
      await tester.pumpAndSettle();
      expect(marker, findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is Div && w.child == '后'), findsNothing);
      expect(mounts, [1, 1, 1]);
      await tester.tapAt(tester.getCenter(parent));
      await tester.pumpAndSettle();
      expect(marker, findsNothing);
      expect(find.byWidgetPredicate((w) => w is Div && w.child == '后'), findsOneWidget);
      expect(mounts, [1, 1, 1]);
    }
  });
}
