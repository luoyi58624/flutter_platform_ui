import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart' show ScrollScope, Div, M2Message, M2Toast;

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  final message = find.byType(M2Message);
  final toast = find.byType(M2Toast);
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Future<GlobalKey> mount(WidgetTester tester, {bool narrow = false}) => Evidence.mount(
    tester,
    GalleryApp(initialPage: Exhibit.named('feedback'), initialDark: narrow, initialRtl: narrow),
    narrow ? const Size(320, 760) : const Size(1240, 920),
    scale: narrow ? 1.5 : 1,
  );

  Future<void> press(WidgetTester tester, String text) async {
    final target = label(text);
    if (target.hitTestable().evaluate().isEmpty) {
      await ScrollScope.reveal(tester.element(target));
      await tester.pumpAndSettle();
    }
    await tester.tapAt(tester.getCenter(target));
    await tester.pumpAndSettle();
  }

  testWidgets('常驻归档操作在离开页面时释放，不向总览泄漏旧提示', (tester) async {
    final root = await mount(tester);
    await press(tester, '归档文件');
    expect(label('撤销'), findsOneWidget);
    expect(label('归档 / 旅行计划.pdf'), findsOneWidget);
    await Evidence.save(tester, root, 'm2-archive-wide');
    await tester.tap(find.byKey(const Key('back')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(message, findsNothing);
    expect(find.byKey(const Key('save')), findsOneWidget);
  });

  testWidgets('新消息替换了撤销条也不改变文件归档状态，页面上的操作仍能还原', (tester) async {
    final root = await mount(tester, narrow: true);
    await press(tester, '归档文件');
    await press(tester, '警告');
    expect(label('撤销'), findsNothing);
    expect(label('存储空间不足'), findsOneWidget);
    expect(label('归档 / 旅行计划.pdf'), findsOneWidget);
    await Evidence.save(tester, root, 'm2-warning-large');
    await press(tester, '移出归档');
    expect(label('旅行计划.pdf'), findsOneWidget);
    expect(label('存储空间不足'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(message, findsNothing);
  });

  testWidgets('窄屏大字 RTL：连续轻提示不遮挡常驻消息，操作只撤销一次', (tester) async {
    final root = await mount(tester, narrow: true);
    await press(tester, '归档文件');
    await press(tester, '短提示');
    await press(tester, '待办提醒');
    expect(toast, findsOneWidget);
    expect(message, findsOneWidget);
    await Evidence.save(tester, root, 'm2-archive-toast-large');
    expect(tester.getBottomLeft(toast).dy, lessThanOrEqualTo(tester.getTopLeft(message).dy));
    await press(tester, '撤销');
    expect(message, findsNothing);
    expect(label('归档文件'), findsOneWidget);
    expect(label('旅行计划.pdf'), findsOneWidget);
    expect(toast, findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(toast, findsNothing);
  });
}
