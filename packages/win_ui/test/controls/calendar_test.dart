import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder day(int n, {int month = 2}) => find.byKey(ValueKey('2024年$month月$n日'));
  Map<Key, WinCommandButton> cells(WidgetTester t) => {
    for (final w in t.widgetList<WinCommandButton>(find.byType(WinCommandButton)))
      if (w.key is ValueKey<String> && (w.key as ValueKey<String>).value.endsWith('日')) w.key!: w,
  };
  testWidgets('Changing calendar labels invalidates the cached day tiles', (t) async {
    Future<void> show(WinLabels labels) async {
      await t.pumpWidget(
        WinStage.build(
          WinCalendar(value: .new(2024, 2, 16), onChanged: (_) {}),
          components: .new(labels: labels),
          width: 355,
        ),
      );
      await t.pumpAndSettle();
    }

    await show(.chinese);
    expect(day(16), findsOneWidget);
    await show(.english);
    expect(day(16), findsNothing);
    expect(find.byKey(const ValueKey('Feb 16, 2024')), findsOneWidget);
    await show(.chinese);
    expect(day(16), findsOneWidget);
  });

  testWidgets('同月单步只更新两个变化的日期格，事件标记按日刷新，换月不复用旧回调', (t) async {
    var selected = DateTime(2024, 2, 16);
    final marked = <int>{};
    late StateSetter update;
    await t.pumpWidget(
      WinStage.build(
        StatefulBuilder(
          builder: (context, set) {
            update = set;
            return Div(
              style: .new(vars: {Tokens.picker: WinPickerThemeData(today: DateTime(2024, 2, 2))}),
              child: WinCalendar(
                value: selected,

                autofocus: true,
                onChanged: (date) => set(() => selected = date),
                hasEvent: (d) => marked.contains(d.day),
              ),
            );
          },
        ),
        width: 355,
      ),
    );
    await t.pumpAndSettle();
    final a = cells(t);
    expect(a, hasLength(42));
    await t.sendKeyEvent(.arrowRight);
    await t.pumpAndSettle();
    final b = cells(t);
    expect(selected, DateTime(2024, 2, 17));
    expect(b.keys.where((k) => !identical(a[k], b[k])), hasLength(2));
    update(() => marked.add(13));
    await t.pumpAndSettle();
    final c = cells(t);
    expect(c.keys.where((k) => !identical(c[k], b[k])), [const ValueKey('2024年2月13日')]);
    await t.sendKeyEvent(.pageDown);
    await t.pumpAndSettle();
    final selectedBefore = selected;
    c[const ValueKey('2024年2月13日')]!.onPressed!();
    await t.pumpAndSettle();
    expect(selected, selectedBefore);
    await t.tap(day(18, month: 3));
    await t.pumpAndSettle();
    expect(selected, DateTime(2024, 3, 18));
  });
}
