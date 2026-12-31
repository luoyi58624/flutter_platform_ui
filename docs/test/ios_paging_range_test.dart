import 'package:core_widgets/cores.dart' show TouchActionScope;
import 'package:core_widgets/flutter_widgets.dart' show ValueKey;
import 'package:docs/examples/ios_ui/pages.dart';
import 'package:docs/examples/ios_ui/range_slider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('窄屏画廊中从圆点拖至图案上方后松手换页，也能直接翻动海报', (tester) async {
    await tester.preview(iosPages(), height: 404);
    expect(tester.label('Orbit'), findsOneWidget);
    final center = tester.getCenter(find.byType(TouchActionScope));
    final drag = await tester.startGesture(center.translate(-38, 0));
    await drag.moveTo(center.translate(0, -128));
    await tester.pumpAndSettle();
    expect(tester.label('Orbit'), findsOneWidget);
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.label('Drift'), findsOneWidget);
    await tester.dragFrom(
      tester.getCenter(find.byType(CupertinoPageView)),
      const .new(-193, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.label('Halo'), findsOneWidget);
  });

  testWidgets('时间段示例：切换为即时更新后松手前就能看到新读数，重置恢复原值', (tester) async {
    await tester.preview(iosRangeSlider(), height: 308);
    final control = find.byType(CupertinoRangeSlider);
    final saved = tester.label('09:00 – 16:00');
    for (final delayed in [true, false]) {
      if (!delayed) {
        await tester.tapAt(tester.getCenter(find.byType(CupertinoSwitch)));
        await tester.pumpAndSettle();
      }
      final range = tester.widget<CupertinoRangeSlider>(control);
      expect(range.commitOnEnd, delayed);
      expect(saved, findsOneWidget);
      final thumb = find.byKey(const ValueKey('slider-thumb-0'));
      final touch = await tester.startGesture(tester.getCenter(thumb));
      await touch.moveBy(const .new(39, 0));
      await tester.pumpAndSettle();
      expect(saved, delayed ? findsOneWidget : findsNothing);
      await touch.up();
      await tester.pumpAndSettle();
      expect(saved, findsNothing);
      await tester.tapLabel('Reset');
      expect(saved, findsOneWidget);
    }
  });
}
