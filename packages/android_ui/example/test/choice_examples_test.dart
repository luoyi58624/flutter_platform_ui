import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show Div;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  testWidgets('整行标签可点；全选统计、半选和清空不包含只读相册', (tester) async {
    await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('checkbox')), const Size(360, 844), scale: 1.15);
    final all = find.byKey(const Key('all-media'));
    final mixed = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.mixed == true);
    expect(find.descendant(of: all, matching: mixed), findsOneWidget);
    expect(GalleryFind.text('2 项 · 144 MB'), findsOneWidget);
    await tester.tap(GalleryFind.text('784 MB'));
    await tester.pumpAndSettle();
    expect(GalleryFind.text('3 项 · 928 MB'), findsOneWidget);
    await tester.tap(all);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('0 项 · 0 MB'), findsOneWidget);
    await tester.tap(all);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('3 项 · 928 MB'), findsOneWidget);
  });

  testWidgets('改变单选业务值时预览密度同步更新', (tester) async {
    await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('radio')), const Size(1240, 920));
    double height() => tester.getSize(find.byKey(const Key('sample-row'))).height;
    final normal = height();
    await tester.tap(find.byKey(const Key('compact')));
    await tester.pumpAndSettle();
    expect(height(), lessThan(normal));
    await tester.tap(find.byKey(const Key('roomy')));
    await tester.pumpAndSettle();
    expect(height(), greaterThan(normal));
  });

  testWidgets('大字 RTL 单选跨行改选，键盘焦点环、勾选标记和实际预览同步', (tester) async {
    final root = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('radio'), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    final compact = find.byKey(const Key('compact'));
    final roomy = find.byKey(const Key('roomy'));
    double height() => tester.getSize(find.byKey(const Key('sample-row'))).height;
    final normal = height();
    await tester.tap(compact, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(height(), lessThan(normal));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(height(), normal);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(height(), greaterThan(normal));
    final marker = find.descendant(
      of: roomy,
      matching: find.byWidgetPredicate((w) => w is Div && w.style?.outline != null),
    );
    expect(marker, findsOneWidget);
    await Evidence.save(tester, root, 'm2-radio-focus');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(height(), lessThan(normal));
    expect(marker, findsNothing);
  });
}
