import 'package:docs/examples/ios_ui/menu.dart';
import 'package:docs/examples/ios_ui/toolbar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('窄屏下拉菜单、提示和筛选气泡互不干扰', (tester) async {
    await tester.preview(iosMenu(), height: 424);
    await tester.tapLabel('Sort');
    await tester.tapLabel('Name');
    expect(tester.label('Name · 3'), findsOneWidget);
    await tester.tapLabel('Filter');
    await tester.tapLabel('Favorites');
    expect(tester.label('Alpine'), findsNothing);
    expect(tester.label('Name · 2'), findsOneWidget);
    await tester.tapLabel('Sort');
    await tester.tapLabel('Reset');
    expect(tester.label('Recent · 3'), findsOneWidget);
  });

  testWidgets('窄屏工具栏切换滤镜，更多菜单可以操作收起的工具', (tester) async {
    await tester.preview(iosToolbar(), height: 372);
    await tester.tapLabel('Cool');
    expect(tester.label('Dawn'), findsOneWidget);
    expect(tester.label('Grid'), findsNothing);
    await tester.tap(find.byType(CupertinoMenuAnchor));
    await tester.pumpAndSettle();
    await tester.tapLabel('Grid');
    final bar = tester.widget<CupertinoToolbar>(find.byType(CupertinoToolbar));
    expect(bar.items.last.selected, isTrue);
  });
}
