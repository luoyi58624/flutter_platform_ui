import 'package:core_widgets/cores.dart' show Div;
import 'package:docs/examples/ios_ui/controls.dart';
import 'package:docs/examples/ios_ui/toolbar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  final glass = find.byWidgetPredicate(
    (w) =>
        w is Div &&
        w.style?.gradient != null &&
        w.style?.backdropFilter != null,
  );

  testWidgets('声音设置：未配置时两排都越界跟随，拖过另一排和开关不触发；松手选择提示音', (tester) async {
    await tester.preview(iosControls(), width: 359, height: 480);
    final version = tester.label('iOS 26');
    final bell = tester.label('Bell');
    final echo = tester.label('Echo');
    final chime = tester.label('Chime');
    final y = tester.getCenter(version).dy;
    bool selected(Finder f) => tester.widget<Div>(f).selected;
    final drag = await tester.startGesture(tester.getCenter(bell));
    await drag.moveTo(.new(tester.getCenter(chime).dx, y));
    await tester.pumpAndSettle();
    expect(glass, findsOneWidget);
    expect(tester.getCenter(glass).dx, closeTo(tester.getCenter(chime).dx, .1));
    expect(selected(bell), isTrue);
    await drag.moveTo(.new(tester.getCenter(echo).dx, y));
    await tester.pumpAndSettle();
    expect(tester.getCenter(glass).dx, closeTo(tester.getCenter(echo).dx, .1));
    await drag.up();
    await tester.pumpAndSettle();
    expect(selected(echo), isTrue);
    expect(selected(version), isTrue);
    final switchVersion = await tester.startGesture(tester.getCenter(version));
    await switchVersion.moveTo(tester.getCenter(chime));
    await tester.pumpAndSettle();
    expect(glass, findsOneWidget);
    expect(selected(version), isTrue);
    await switchVersion.up();
    await tester.pumpAndSettle();
    expect(selected(tester.label('iOS 18')), isTrue);
    expect(selected(echo), isTrue);
  });

  testWidgets('明信片：两组默认都跟随，越过另一组仍只激活起手组的边缘项', (tester) async {
    await tester.preview(iosToolbar(), width: 359, height: 480);
    CupertinoToolbar bar() =>
        tester.widget<CupertinoToolbar>(find.byType(CupertinoToolbar));
    final warm = tester.getCenter(tester.label('Warm'));
    final cool = tester.getCenter(tester.label('Cool'));
    final flip = tester.getCenter(tester.label('Flip'));
    final grid = tester.getCenter(tester.label('Grid'));
    final left = await tester.startGesture(warm);
    await left.moveTo(warm.translate(0, -170));
    await tester.pumpAndSettle();
    expect(glass, findsOneWidget);
    await left.moveTo(cool.translate(0, -195));
    await tester.pumpAndSettle();
    expect(tester.getCenter(glass).dx, closeTo(cool.dx, .1));
    await left.moveTo(grid.translate(0, -185));
    await tester.pumpAndSettle();
    expect(tester.getCenter(glass).dx, inInclusiveRange(cool.dx, cool.dx + 9));
    expect(tester.label('Dusk'), findsOneWidget);
    await left.up();
    await tester.pumpAndSettle();
    expect(tester.label('Dawn'), findsOneWidget);
    expect(bar().items.last.selected, isFalse);
    final right = await tester.startGesture(flip);
    await right.moveTo(grid.translate(0, -211));
    await tester.pumpAndSettle();
    expect(glass, findsOneWidget);
    expect(tester.getCenter(glass).dx, closeTo(grid.dx, .1));
    expect(bar().items.last.selected, isFalse);
    await right.up();
    await tester.pumpAndSettle();
    expect(bar().items.last.selected, isTrue);
    expect(bar().items[3].selected, isFalse);
    expect(glass, findsNothing);
  });
}
