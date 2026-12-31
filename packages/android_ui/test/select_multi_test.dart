import 'package:android_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  testWidgets('多选业务勾选与数量限制实时更新，明暗切换保留模型，清空不关闭面板', (tester) async {
    final model = ValueNotifier<List<int>>([1]);
    final key = GlobalKey<SelectState<int>>();
    addTearDown(model.dispose);
    Widget scene(bool dark) => AndroidTestHost.build(
      SizedBox(
        width: 280,
        child: AndroidSelect<int>.multi(
          key: key,
          modelValues: model,
          max: 2,
          clearable: true,
          options: [for (var i = 1; i <= 3; i++) SelectOption(value: i, label: '$i')],
        ),
      ),
      brightness: dark ? .dark : .light,
    );
    await tester.pumpWidget(scene(false));
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(2)));
    await tester.pumpAndSettle();
    expect(model.value, [1, 2]);
    expect(tester.widget<Div>(find.byKey(ValueKey(3))).disabled, true);
    await tester.pumpWidget(scene(true));
    await tester.pumpAndSettle();
    expect(key.currentState!.values, [1, 2]);
    expect(key.currentState!.isOpen, true);
    final row = tester.widget<Div>(find.byKey(ValueKey(3)));
    expect(row.semantics!.properties.onTap, isNull);
    key.currentState!.clear();
    await tester.pumpAndSettle();
    expect(model.value, isEmpty);
    expect(key.currentState!.isOpen, true);
    key.currentState!.close();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
