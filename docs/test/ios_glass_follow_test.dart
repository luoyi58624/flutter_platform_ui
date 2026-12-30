import 'package:core_widgets/cores.dart' show Div;
import 'package:docs/examples/ios_ui/list_section.dart';
import 'package:docs/examples/ios_ui/navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  final lens = find.byWidgetPredicate(
    (w) =>
        w is Div &&
        w.style?.gradient != null &&
        w.style?.backdropFilter != null,
  );

  testWidgets('旅行示例：收藏滑向探索，移到栏外不松手维持预览，松手只切换一次', (tester) async {
    await tester.preview(iosNavigation(), height: 326);
    await tester.tapLabel('Favorites');
    expect(tester.label('Osaka'), findsOneWidget);
    final a = tester.getCenter(tester.label('Favorites'));
    final b = tester.getCenter(tester.label('Explore'));
    final drag = await tester.startGesture(a);
    await drag.moveTo(b);
    await tester.pumpAndSettle();
    await drag.moveTo(b.translate(0, -90));
    await tester.pumpAndSettle();
    expect(lens, findsOneWidget);
    expect(tester.getCenter(lens).dx, closeTo(b.dx, .5));
    expect(tester.label('Osaka'), findsOneWidget);
    await drag.up();
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
    expect(tester.label('Kyoto'), findsOneWidget);
  });

  testWidgets('提醒设置：偏心按住版本分段，慢速经过中线、移出，再松手切换样式', (tester) async {
    await tester.preview(iosListSection(), width: 352, height: 400);
    final origin = tester.getCenter(tester.label('iOS 26'));
    final drag = await tester.startGesture(origin.translate(25, 0));
    await tester.pumpAndSettle();
    for (var i = 1; i <= 26; i++) {
      await drag.moveTo(origin.translate(25 - i * 5.0, i > 21 ? 55 : 0));
      await tester.pump(const .new(milliseconds: 8));
      expect(tester.getCenter(lens).dx, closeTo(origin.dx - i * 5, .2));
    }
    CupertinoVersion version() =>
        CupertinoComponents.of(tester.element(find.byType(CupertinoSwitch)))
            .version;
    expect(version(), CupertinoVersion.ios26);
    await drag.up();
    await tester.pumpAndSettle();
    expect(version(), CupertinoVersion.ios18);
    expect(lens, findsNothing);
    expect(tester.label('9 AM'), findsOneWidget);
  });
}
