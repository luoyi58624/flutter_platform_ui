import 'package:android_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  testWidgets('触屏根项与原位子菜单复用基础返回行，选择关闭整组且不重复执行', (tester) async {
    final key = GlobalKey<MenuBarState>();
    var calls = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidMenuBar(
          key: key,
          items: [
            AndroidMenuItem(
              title: '文件',
              children: [
                AndroidMenuItem(
                  title: '更多',
                  children: [AndroidMenuItem(title: '详情', onPressed: () => calls++)],
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final root = find.byWidgetPredicate((w) => w is Div && w.key == ValueKey<Object>('文件'));
    Finder row(String title) => find
        .ancestor(
          of: find.byWidgetPredicate((w) => w is Text && w.data == title),
          matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
        )
        .first;
    await tester.tap(root);
    await tester.pumpAndSettle();
    await tester.tap(row('更多'));
    await tester.pumpAndSettle();
    expect(row('详情').hitTestable(), findsOneWidget);
    await tester.tap(row('详情'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(key.currentState!.openedKey, isNull);
    expect(find.byType(Menu), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.android}));
}
