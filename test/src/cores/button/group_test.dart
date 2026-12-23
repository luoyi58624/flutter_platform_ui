import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  testWidgets('普通按钮组每次点击返回选项值或索引，忽略禁用项且不保留选中值', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      buttons(
        ElButtonGroup<int>(
          onChanged: taps.add,
          children: const [
            ElOption(label: 'A', value: 42),
            ElOption(label: 'B'),
            ElOption(label: 'C', disabled: true),
          ],
        ),
        components: const ButtonComponents(true),
      ),
    );

    for (final label in ['A', 'A', 'B', 'C']) {
      await tester.tap(find.byWidgetPredicate((w) => w is ElView && w.child == label));
      await tester.pump();
    }
    expect(taps, [42, 42, 1]);
    expect(tester.state<ElButtonGroupState<int>>(find.byType(ElButtonGroup<int>)).value, isNull);
  });

  const options = [ElOption(label: '甲'), ElOption(label: '乙'), ElOption(label: '丙', disabled: true)];

  Future<void> tap(WidgetTester tester, int i) async {
    await tester.tap(buttonSurface.at(i));
    await tester.pump();
  }

  testWidgets('单选可取消，切换品牌保留选值，切回普通操作组时清空', (tester) async {
    final values = <int?>[];
    final key = GlobalKey<ElButtonGroupState<int?>>();
    Future<void> show({bool mandatory = false, bool desktop = false}) => tester.pumpWidget(
      buttons(
        ElButtonGroup<int?>.single(key: key, children: options, mandatory: mandatory, onChanged: values.add),
        components: ButtonComponents(desktop),
      ),
    );
    await show();
    await tap(tester, 0);
    await tap(tester, 0);
    await tap(tester, 1);
    await show(mandatory: true, desktop: true);
    await tap(tester, 1);
    await tap(tester, 2);
    expect(values, [0, null, 1]);
    expect(key.currentState!.value, 1);
    expect(tester.widget<ElView>(buttonSurface.at(1)).semantics!.properties.selected, isTrue);
    await tester.pumpWidget(buttons(ElButtonGroup<int?>(key: key, children: options)));
    expect(key.currentState!.value, isNull);
  });

  testWidgets('多选保留集合类型与原值，双向同步，mandatory 阻止移除最后一项', (tester) async {
    Future<void> check<D extends Iterable<int>>(D initial, D replacement) async {
      final model = ValueNotifier<D>(initial);
      addTearDown(model.dispose);
      final changes = <D>[];
      await tester.pumpWidget(
        buttons(ElButtonGroup<D>.multi(children: options, modelValue: model, onChanged: changes.add, mandatory: true)),
      );
      await tap(tester, 1);
      expect(initial, orderedEquals([0]));
      expect(model.value, orderedEquals([0, 1]));
      await tap(tester, 0);
      await tap(tester, 1);
      expect(model.value, orderedEquals([1]));
      expect(changes, hasLength(2));
      model.value = replacement;
      await tester.pump();
      expect(changes.last, same(replacement));
      expect(tester.widget<ElView>(buttonSurface.first).selected, isTrue);
      expect(tester.widget<ElView>(buttonSurface.at(1)).selected, isFalse);
    }

    await check<List<int>>([0], [0]);
    await check<Set<int>>({0}, {0});
  });
}
