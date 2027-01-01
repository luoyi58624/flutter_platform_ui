import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder row(int column, int value) => find.byKey(ValueKey((column, value)));
  final options = [
    PickerOption(value: 1, label: 'One'),
    PickerOption(value: 2, label: 'Two'),
    PickerOption(value: 3, label: 'Disabled', disabled: true),
  ];

  testWidgets('五行视口/标题/选中底色与单份波纹，键盘跳禁用并保持单列焦点', (tester) async {
    final key = GlobalKey<PickerState<int>>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: Picker(key: key, columns: [options], columnLabels: ['号码']),
        ),
      ),
    );
    final first = tester.widget<Div>(row(0, 1));
    expect(tester.getSize(row(0, 1)).height, 48);
    expect(tester.getSize(find.byType(Scroll)).height, 240);
    final title = find.byWidgetPredicate((w) => w is Div && w.child == '号码');
    expect(tester.getSize(title).height, 32);
    expect(tester.widget<Div>(title).style!.fontSize, 12);
    final vars = Div.of(tester.element(row(0, 1)));
    expect(first.style!.bgColor, vars.primary.withValues(alpha: .08));
    expect(first.style!.fontSize, 16);
    expect(first.style!.onTap?.bgColor, isNull);
    expect(tester.widget<Div>(row(0, 3)).semantics!.properties.onTap, isNull);
    // 只有键盘换焦点亮指示；程序 focusColumn 不等同于 Tab 导航。
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row(0, 1)).style!.bgColor, vars.primary.withValues(alpha: .16));
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, [2]);
    expect(tester.widget<Div>(row(0, 2)).style!.bgColor, vars.primary.withValues(alpha: .16));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, [1]);
    await tester.tap(row(0, 1));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row(0, 1)).style!.bgColor, vars.primary.withValues(alpha: .08));
    final semantics = tester.ensureSemantics();
    expect(tester.getSemantics(row(0, 1)).label, 'One');
    semantics.dispose();
  });

  testWidgets('暗色重建保留级联模型，RTL 跨列/双倍文字/窄屏与局部样式覆盖', (tester) async {
    final key = GlobalKey<PickerState<int>>();
    Widget scene(Brightness brightness) => AndroidTestHost.build(
      MediaQuery(
        data: MediaQueryData(size: Size(240, 800), textScaler: TextScaler.linear(2)),
        child: SizedBox(
          width: 240,
          child: Picker(
            key: key,
            columns: [options, options],
            columnLabels: ['很长的第一列标题', '第二列'],
            style: const .new(
              vars: {Tokens.picker: PickerThemeData(labelStyle: .new(maxLines: 1, textOverflow: .ellipsis))},
            ),
          ),
        ),
      ),
      brightness: brightness,
      direction: .rtl,
    );
    await tester.pumpWidget(scene(.light));
    await tester.tap(row(0, 2));
    await tester.pumpAndSettle();
    final state = key.currentState!;
    await tester.pumpWidget(scene(.dark));
    await tester.pumpAndSettle();
    expect(key.currentState, same(state));
    expect(state.resolved.selected, [2, 1]);
    expect(tester.getSize(row(0, 1)).height, 72);
    final long = find.descendant(
      of: row(0, 3),
      matching: find.byWidgetPredicate((w) => w is Div && w.child == 'Disabled'),
    );
    expect(tester.widget<Div>(long).style!.maxLines, 1);
    expect(tester.widget<Div>(long).style!.textOverflow, TextOverflow.ellipsis);
    expect(tester.getSemantics(row(0, 3)).label, 'Disabled');
    expect(tester.getTopLeft(row(0, 1)).dx, greaterThan(tester.getTopLeft(row(1, 1)).dx));
    state.focusColumn(0);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(state.value, [2, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('长列初值与外部值定位，禁用/只读不提交，缩短数据与销毁无残留', (tester) async {
    final key = GlobalKey<PickerState<int>>();
    final model = ValueNotifier<List<int>>([70]);
    addTearDown(model.dispose);
    Widget scene({bool readOnly = false, bool disabled = false, int count = 100}) => AndroidTestHost.build(
      SizedBox(
        width: 200,
        child: Picker(
          key: key,
          modelValue: model,
          readOnly: readOnly,
          disabled: disabled,
          columns: [List.generate(count, (i) => PickerOption(value: i, label: 'item$i'))],
        ),
      ),
    );
    await tester.pumpWidget(scene());
    await tester.pumpAndSettle();
    expect(row(0, 70).hitTestable(), findsOneWidget);
    model.value = [10];
    await tester.pumpAndSettle();
    expect(row(0, 10).hitTestable(), findsOneWidget);
    await tester.pumpWidget(scene(readOnly: true));
    key.currentState!.choose(0, 11);
    await tester.pumpAndSettle();
    expect(model.value, [10]);
    await tester.pumpWidget(scene(disabled: true, count: 2));
    await tester.pumpAndSettle();
    expect(key.currentState!.resolved.selected, [0]);
    expect(model.value, [10]);
    expect(tester.widget<Div>(row(0, 0)).style!.onDisabled!.opacity, 1);
    await tester.pumpWidget(SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
