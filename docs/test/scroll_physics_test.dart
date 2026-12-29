import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollScope;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:docs/examples/scroll/physics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Clamp 拉伸画面，Bounce 移动正文；减速后轻点一次选中实际命中的行', (t) async {
    await t.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Center(
          child: SizedBox(width: 232, child: ScrollPhysicsExample()),
        ),
      ),
    );
    final lists = find.byType(Scroll);
    final axes = t.widgetList<ScrollScope>(find.byType(ScrollScope)).toList();
    for (var i = 0; i < 2; i++) {
      final drag = await t.startGesture(t.getCenter(lists.at(i)));
      await drag.moveBy(const .new(0, 40));
      await drag.moveBy(const .new(0, 64));
      await t.pump();
      final stretch = t.widget<StretchEffect>(find.byType(StretchEffect));
      expect(stretch.stretchStrength, i == 0 ? isPositive : isZero);
      expect(axes[i].main.pixels, i == 0 ? isZero : isNegative);
      await drag.up();
      await t.pumpAndSettle();
      expect(axes[i].main.pixels, 0);
    }

    final rows = find.byWidgetPredicate(
      (w) => w is Div && w.event?.onTap != null,
    );
    for (var i = 0; i < 2; i++) {
      final list = lists.at(i);
      await t.fling(list, const .new(0, -80), 2000);
      await t.pump();
      await t.pump(.new(milliseconds: i == 0 ? 620 : 1150));
      expect(axes[i].main.velocity, inExclusiveRange(0, 240));
      final row = find.descendant(of: list, matching: rows).hitTestable().first;
      final label = t.widget<Div>(row).child;
      await t.tap(row);
      await t.pumpAndSettle();
      expect(t.widget<Div>(row).child, '已选$label');
    }
  });
}
