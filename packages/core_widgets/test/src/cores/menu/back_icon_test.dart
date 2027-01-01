import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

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
  for (final direction in TextDirection.values) {
    testWidgets('桌面 ${direction.name} 只保留可见槽位；空占位和快捷键变化不挪标题或重挂业务图标', (t) async {
      final mounts = [0, 0, 0];
      final title = _Kept('标题', () => mounts[0]++);
      final leading = _Kept('前', () => mounts[1]++);
      final trailing = _Kept('后', () => mounts[2]++);
      final panel = find.byType(Menu);
      Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
      Future<void> mount({required bool compact}) async {
        await t.pumpWidget(
          ElTestApp(
            home: Directionality(
              textDirection: direction,
              child: Center(
                child: Menu(
                  style: .new(
                    style: const .new(width: 280),
                    leadingStyle: const .new(width: 24),
                    leadingGap: 8,
                    trailingStyle: const .new(width: 18),
                    trailingGap: 6,
                    shortcutPolicy: compact ? .hidden : .auto,
                  ),
                  items: [
                    MenuItem(
                      title: title,
                      leading: leading,
                      trailing: trailing,
                      shortcut: .copy,
                      children: const [MenuItem(title: '子项')],
                    ),
                    const MenuItem(title: '空行'),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final edge = t.getRect(panel);
        for (final text in ['标题', '空行']) {
          final rect = t.getRect(label(text));
          expect(direction == .ltr ? rect.left - edge.left : edge.right - rect.right, 32);
        }
        expect(mounts, [1, 1, 1]);
      }

      await mount(compact: false);
      final icon = t.getRect(label('后'));
      await mount(compact: true);
      expect(t.getRect(label('后')), icon);
      await mount(compact: false);
      // 只有触屏返回首行才会切换前缀。桌面不构建备用栈和隐藏分支。
      expect(find.descendant(of: panel, matching: find.byType(IndexedStack)), findsNothing);
      expect(find.descendant(of: panel, matching: find.byType(Offstage)), findsNothing);
    }, variant: TargetPlatformVariant.only(.windows));
  }

  testWidgets('返回图标临时替换前缀并隐藏后缀，标题和两侧自定义槽位 State 始终只挂载一次', (tester) async {
    final mounts = [0, 0, 0];
    final back = Components.instance.icons.back;
    final title = _Kept('父项', () => mounts[0]++);
    final leading = _Kept('前', () => mounts[1]++);
    final trailing = _Kept('后', () => mounts[2]++);
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Menu(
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
  }, variant: TargetPlatformVariant.only(.android));
}
