import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:docs/gallery.dart' show ExampleGallery;
import 'package:docs/preview.g.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ios_preview.dart';

void main() {
  // el_docs 在 280 点宽的预览里四边各留 24 点。不要用缩小文字来消除溢出。
  Future<void> preview(WidgetTester tester, String id) async {
    final entry = exampleIndex.singleWhere((e) => e.id == id);
    Components.instance = ExampleGallery.componentsFor(id);
    await tester.pumpWidget(
      App(
        child: Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(
              width: 232,
              height: entry.preview.size!.height - 48,
              child: MediaQuery(
                data: const .new(
                  textScaler: .linear(2),
                  platformBrightness: .dark,
                ),
                child: entry.build(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const .new(milliseconds: 250));
  }

  for (final entry in exampleIndex.where((e) => e.preview.group == 'iOS')) {
    testWidgets('窄屏双倍字号下 ${entry.id} 能在文档标注的空间内布局', (tester) async {
      await preview(tester, entry.id);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('声音设置放大后可滚到末尾，按住提示音越界改选不带动父滚动', (tester) async {
    await preview(tester, 'iosControls');
    await tester.pumpAndSettle();
    final bell = tester.label('Bell');
    final echo = tester.label('Echo');
    final host = find.ancestor(of: bell, matching: find.byType(Scroll)).last;
    final scroll = tester.state<ScrollState>(host);
    expect(scroll.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(bell.hitTestable(), findsOneWidget);
    final start = scroll.offset;
    final touch = await tester.startGesture(tester.getCenter(bell));
    await touch.moveBy(const .new(0, -80));
    await touch.moveTo(tester.getCenter(echo).translate(0, -140));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(bell).selected, isTrue);
    expect(scroll.offset, start);
    await touch.up();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(echo).selected, isTrue);
    expect(tester.widget<Div>(tester.label('iOS 26')).selected, isTrue);
  });

  testWidgets('日期放大后连续反向滚动只切换月份，父视口保持原位', (tester) async {
    await preview(tester, 'iosDatePicker');
    await tester.pumpAndSettle();
    final month = find.byType(ListWheelScrollView).at(1);
    final host = find.ancestor(of: month, matching: find.byType(Scroll)).last;
    final scroll = tester.state<ScrollState>(host);
    expect(scroll.maxScrollExtent, greaterThan(0));
    final start = scroll.maxScrollExtent / 2;
    scroll.jumpTo(start);
    await tester.pumpAndSettle();
    int index() =>
        (tester.widget<ListWheelScrollView>(month).controller!
                as FixedExtentScrollController)
            .selectedItem;
    final before = index();
    await tester.drag(month, const .new(0, -85));
    await tester.pumpAndSettle();
    final after = index();
    expect(after, greaterThan(before));
    expect(scroll.offset, start);
    await tester.drag(month, const .new(0, 85));
    await tester.pumpAndSettle();
    expect(index(), lessThan(after));
    expect(scroll.offset, start);
  });
}
