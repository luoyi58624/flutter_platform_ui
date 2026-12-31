import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  final glass = find.byWidgetPredicate((w) => w is Div && w.style?.gradient != null && w.style?.backdropFilter != null);
  Finder thumb(int i) => find.byKey(ValueKey('slider-thumb-$i'));
  Widget host(Widget child, {IosVersion version = .ios26, bool rtl = false}) {
    Components.instance = IosComponents(version: version);
    return MediaQuery(
      data: const .new(),
      child: Directionality(
        textDirection: rtl ? .rtl : .ltr,
        child: App(
          child: Center(child: SizedBox(width: 338, child: child)),
        ),
      ),
    );
  }

  testWidgets('双端点：拖动只抬起操作中的滑钮，越界仍跟手，取消不提交，松手只提交一次', (tester) async {
    final model = ValueNotifier<List<double>>([20, 70]);
    addTearDown(model.dispose);
    final changed = <List<double>>[];
    final starts = <List<double>>[];
    final ends = <List<double>>[];
    await tester.pumpWidget(
      host(
        Slider<List<double>>.range(
          disableSwap: true,
          modelValue: model,
          max: 100,
          step: 5,
          commitOnEnd: true,
          onChanged: changed.add,
          onChangeStart: starts.add,
          onChangeEnd: ends.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final x = tester.getCenter(thumb(0));
    for (final cancel in [true, false]) {
      final drag = await tester.startGesture(x);
      await drag.moveBy(const .new(60, -12));
      await drag.moveBy(const .new(0, -100));
      await tester.pumpAndSettle();
      expect(glass, findsOneWidget);
      expect(tester.getCenter(glass).dx, closeTo(x.dx + 60, .1));
      expect(model.value, [20, 70]);
      expect(changed, isEmpty);
      if (cancel) {
        await drag.cancel();
      } else {
        await drag.up();
      }
      await tester.pumpAndSettle();
      expect(glass, findsNothing);
      if (cancel) {
        expect(tester.getCenter(thumb(0)), x);
        expect(ends, isEmpty);
      }
    }
    expect(starts, [
      [20, 70],
      [20, 70],
    ]);
    expect(changed, [
      [40, 70],
    ]);
    expect(ends, changed);
    expect(model.value, [40, 70]);
  });

  testWidgets('端点默认不能穿越，可选允许交换；区间始终有序', (tester) async {
    for (final locked in [true, false]) {
      final results = <List<double>>[];
      await tester.pumpWidget(
        host(
          Slider<List<double>>.range(
            key: ValueKey(locked),
            value: const [20, 60],
            max: 100,
            step: 10,
            disableSwap: locked,
            onChanged: results.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final drag = await tester.startGesture(tester.getCenter(thumb(0)));
      await drag.moveBy(const .new(210, 0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(results.last, locked ? [60, 60] : [60, 90]);
    }
  });

  testWidgets('RTL 键盘调下限，双端点读屏标签独立，换风格和禁用不丢值', (tester) async {
    final model = ValueNotifier<List<double>>([20, 70]);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    addTearDown(model.dispose);
    Widget app({bool disabled = false}) => host(
      Slider<List<double>>.range(
        disableSwap: true,
        modelValue: model,
        max: 100,
        step: 5,
        focusNode: focus,
        disabled: disabled,
        valueLabelFormat: (v, i) => '${i == 0 ? 'From' : 'To'} ${v.round()}',
      ),
      version: disabled ? .ios26 : .ios18,
      rtl: true,
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb(0)).dx, greaterThan(tester.getCenter(thumb(1)).dx));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(model.value, [25, 70]);
    Finder spoken(String value) => find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.value == value);
    expect(spoken('From 25'), findsOneWidget);
    expect(spoken('To 70'), findsOneWidget);
    await tester.pumpWidget(app(disabled: true));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byType(Slider<List<double>>)));
    await tester.pumpAndSettle();
    expect(model.value, [25, 70]);
    expect(focus.hasFocus, isFalse);
  });
}
