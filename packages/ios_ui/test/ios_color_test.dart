import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {IosVersion version = .ios26}) {
    Components.instance = IosComponents(version: version);
    return App(
      child: IosApp(
        home: Scaffold(
          body: Center(child: SizedBox(width: 320, child: child)),
        ),
      ),
    );
  }

  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Finder plane(String title) => find.byWidgetPredicate(
    (w) => w is Div && w.semantics?.properties.label == title && w.semantics?.properties.slider == true,
  );
  final field = find.byType(Input);
  final well = find.byType(IosColorWell);
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tapAt(tester.getCenter(finder.first));
    await tester.pumpAndSettle();
  }

  testWidgets('预设网格单笔滑选只写入一次，移出或取消不提交并保留透明度', (tester) async {
    final model = ValueNotifier(const Color(0x80336699));
    addTearDown(model.dispose);
    final calls = <Color>[];
    await tester.pumpWidget(host(IosColorPicker(modelValue: model, onChanged: calls.add)));
    await tester.pumpAndSettle();
    final grid = plane('网格');
    final area = tester.getRect(grid);
    expect(area.width, 320);
    expect(area.height, closeTo(320 / 1.55, .1));
    for (final how in ['cancel', 'out', 'accept']) {
      final drag = await tester.startGesture(area.center);
      await drag.moveTo(area.topLeft.translate(16, 12));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      if (how == 'cancel') {
        await drag.cancel();
      } else {
        if (how == 'out') await drag.moveTo(area.topCenter.translate(0, -100));
        await drag.up();
      }
      await tester.pumpAndSettle();
    }
    expect(calls.length, 1);
    expect(model.value.toARGB32(), 0x80ffffff);
    expect(tester.state<InputState>(field).text, 'FFFFFF');
  });

  testWidgets('光谱越界取边缘，灰阶后还原色相；输入、RGB 通道和外部更新共用模型', (tester) async {
    final model = ValueNotifier(const Color(0xff00ff00));
    addTearDown(model.dispose);
    await tester.pumpWidget(host(IosColorPicker(modelValue: model, initialMode: .spectrum)));
    await tester.pumpAndSettle();
    final surface = tester.getRect(plane('光谱'));
    for (final x in [-20.0, surface.width + 20]) {
      final drag = await tester.startGesture(surface.center);
      await drag.moveTo(surface.topLeft.translate(x, -40));
      await drag.up();
      await tester.pumpAndSettle();
      expect(model.value.toARGB32(), x < 0 ? 0xffffffff : 0xff00ff00);
    }
    final spectrum = find.semantics.byPredicate((node) => node.label == '光谱' && node.flagsCollection.isSlider);
    expect(spectrum.evaluate().single.increasedValue, isEmpty);
    final next = spectrum.evaluate().single.decreasedValue;
    tester.semantics.decrease(spectrum);
    await tester.pumpAndSettle();
    expect(next, model.value.toHex().toUpperCase());
    await tap(tester, field);
    tester.testTextInput.enterText('#c01e74');
    await tester.pump();
    expect(tester.state<InputState>(field).text.toUpperCase(), 'C01E74');
    expect(model.value.toARGB32(), 0xffc01e74);
    tester.testTextInput.enterText('12');
    await tester.pump();
    expect(model.value.toARGB32(), 0xffc01e74);
    await tap(tester, label('滑块'));
    expect(tester.state<InputState>(field).text, 'C01E74');
    expect(find.byType(Slider<double>), findsNWidgets(4));
    model.value = const .new(0xff1199bb);
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(field).text, '1199BB');
    final red = tester.getRect(find.byType(Slider<double>).first);
    await tester.tapAt(red.centerRight.translate(-2, 0));
    await tester.pumpAndSettle();
    expect(model.value.toHex(hasLeading: false).toUpperCase(), 'FF99BB');
  });

  testWidgets('受控颜色拒绝修改时，色相和完整色码都以外部颜色为准', (tester) async {
    final requests = <Color>[];
    await tester.pumpWidget(
      host(IosColorPicker(value: const .new(0xff00ff00), initialMode: .spectrum, onChanged: requests.add)),
    );
    await tester.pumpAndSettle();
    final hue = find.byType(Slider<double>).first;
    await tap(tester, hue);
    expect(requests, hasLength(1));
    expect(tester.widget<Slider<double>>(hue).value, 120);
    await tap(tester, field);
    tester.testTextInput.enterText('C01E74');
    await tester.pumpAndSettle();
    expect(requests.last.toARGB32(), 0xffc01e74);
    expect(tester.state<InputState>(field).text, '00FF00');
    expect(requests, hasLength(2));
  });

  testWidgets('色板焦点和读屏命令共用色表；透明度与禁用中的触摸互不干扰', (tester) async {
    final model = ValueNotifier(const Color(0xff345678));
    final focus = FocusNode();
    addTearDown(focus.dispose);
    addTearDown(model.dispose);
    Widget app({bool disabled = false}) =>
        host(IosColorPicker(modelValue: model, planeFocusNode: focus, disabled: disabled));
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(model.value.toARGB32(), 0xffffffff);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final grid = plane('网格');
    final swatch = model.value;
    expect(swatch.r, greaterThan(swatch.g));
    final palette = find.semantics.byPredicate((node) => node.label == '网格' && node.flagsCollection.isSlider);
    final announced = palette.evaluate().single.increasedValue;
    tester.semantics.increase(palette);
    await tester.pumpAndSettle();
    expect(model.value.g, greaterThan(swatch.g));
    expect(announced, model.value.toHex().toUpperCase());
    tester.semantics.decrease(palette);
    await tester.pumpAndSettle();
    expect(model.value, swatch);
    final opacity = tester.getRect(find.byType(Slider<double>));
    await tester.tapAt(opacity.centerLeft.translate(2, 0));
    await tester.pumpAndSettle();
    expect(model.value.a, 0);
    expect(model.value.toHex(hasLeading: false).toUpperCase(), swatch.toHex(hasLeading: false).toUpperCase());
    final prev = model.value;
    final drag = await tester.startGesture(tester.getCenter(grid));
    await drag.moveBy(const .new(44, 22));
    await tester.pump();
    await tester.pumpWidget(app(disabled: true));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(grid).semantics!.properties.onIncrease, isNull);
    expect(model.value, prev);
    model.value = const .new(0x80446622);
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(field).text, '446622');
  });

  for (final version in IosVersion.values) {
    testWidgets('$version 色井独立草稿，取消不回写、确认只交一次，外部改值撤销旧会话', (tester) async {
      final model = ValueNotifier<Color?>(const .new(0x4000ffee));
      addTearDown(model.dispose);
      final calls = <Color?>[];
      Widget app({bool disabled = false}) => host(
        IosColorWell(modelValue: model, onChanged: calls.add, supportsOpacity: false, disabled: disabled),
        version: version,
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(tester.getSize(well).width, greaterThanOrEqualTo(44));
      for (final accept in [false, true]) {
        await tap(tester, well);
        expect(find.byType(Slider<double>), findsNothing);
        final area = tester.getRect(plane('网格'));
        await tester.tapAt(area.topLeft.translate(area.width * .05, area.height * .06));
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
        expect(model.value!.toARGB32(), 0x4000ffee);
        await tap(tester, label(accept ? '完成' : '取消'));
        expect(field, findsNothing);
      }
      expect(calls.length, 1);
      expect(model.value!.toARGB32(), 0xffffffff);
      await tap(tester, well);
      await tap(tester, plane('网格'));
      model.value = const .new(0xff112233);
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(model.value!.toARGB32(), 0xff112233);
      await tester.pumpWidget(app(disabled: true));
      await tap(tester, well);
      expect(field, findsNothing);
      expect(calls.length, 2);
    });
  }
}
