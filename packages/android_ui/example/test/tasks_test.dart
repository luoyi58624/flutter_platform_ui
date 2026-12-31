import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show Div, AndroidInput, AndroidProgress;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  testWidgets('传输可继续、暂停、完成、复位；窄屏时读数不压进轨道，离开后停表', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('progress'), initialRtl: true, initialDark: true),
      const Size(320, 760),
      scale: 1.5,
    );
    expect(tester.getSize(GalleryFind.text('42%')).height, greaterThan(15));
    final transfer = find.byKey(const Key('transfer'));
    await tester.tap(transfer);
    await tester.pump(const Duration(milliseconds: 500));
    expect(GalleryFind.text('46%'), findsOneWidget);
    await tester.tap(transfer);
    await tester.pump(const Duration(seconds: 2));
    expect(GalleryFind.text('46%'), findsOneWidget);
    await tester.tap(transfer);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(GalleryFind.text('100%'), findsOneWidget);
    await tester.tap(find.byKey(const Key('scan')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AndroidProgress), findsNWidgets(4));
    await Evidence.save(tester, key, 'm2-progress-running');
    await tester.tap(transfer);
    await tester.pump();
    expect(GalleryFind.text('0%'), findsOneWidget);
    await tester.tap(find.byKey(const Key('back')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('多次切换页签，预览读取最新草稿，返回同一个编辑器', (tester) async {
    await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('tabs')), const Size(390, 844));
    final editor = find.byType(AndroidInput);
    final input = tester.state(editor);
    Finder tab(String label) => find.byWidgetPredicate((w) => w is Div && w.child == label);
    for (final text in ['第一次编辑', '第二次编辑']) {
      await tester.tap(editor);
      await tester.pump();
      tester.testTextInput.enterText(text);
      await tester.pump();
      await tester.tap(tab('预览'));
      await tester.pumpAndSettle();
      expect(GalleryFind.text(text), findsOneWidget);
      expect(editor, findsNothing);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.tap(tab('草稿'));
      await tester.pumpAndSettle();
      expect(tester.state(editor), same(input));
    }
  });
}
