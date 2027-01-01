import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  testWidgets('色轮以圆心为原点，色相保留到灰阶，越界拖动不改变明度和透明度', (t) async {
    var value = const HSVColor.fromAHSV(.4, 120, .6, .8);
    await t.pumpWidget(
      WinStage.build(
        StatefulBuilder(
          builder: (context, set) =>
              WinColorSpectrum(value: value, shape: .ring, onChanged: (next) => set(() => value = next)),
        ),
        width: 180,
        rtl: true,
      ),
    );
    final spectrum = find.byType(WinColorSpectrum);
    final center = t.getCenter(spectrum);
    await t.tapAt(center);
    await t.pumpAndSettle();
    expect(value.saturation, closeTo(0, .001));
    expect(value.hue, 120);
    await t.tapAt(center + const Offset(0, 45));
    await t.pumpAndSettle();
    expect(value.hue, closeTo(90, .01));
    expect(value.saturation, closeTo(.5, .001));
    await t.dragFrom(center, const Offset(-135, 0));
    await t.pumpAndSettle();
    expect(value.hue, closeTo(180, .01));
    expect(value.saturation, 1);
    expect(value.value, .8);
    expect(value.alpha, .4);
    await t.sendKeyDownEvent(.shiftLeft);
    await t.sendKeyEvent(.arrowRight);
    await t.pump();
    expect(value.hue, closeTo(190, .01));
    await t.sendKeyEvent(.arrowDown);
    await t.sendKeyUpEvent(.shiftLeft);
    await t.pumpAndSettle();
    expect(value.hue, closeTo(190, .01));
    expect(value.saturation, closeTo(.9, .001));
  });

  testWidgets('光谱朗读命令随当前值递增，禁用或卸载后不再提交', (t) async {
    final changes = <double>[];
    Widget root(double hue, {bool enabled = true}) => WinStage.build(
      SizedBox(
        height: 128,
        child: WinColorSpectrum(
          value: .fromAHSV(1, hue, .6, 1),
          onChanged: enabled ? (next) => changes.add(next.hue) : null,
        ),
      ),
    );
    await t.pumpWidget(root(22));
    final hit = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '色相与饱和度');
    final increase = t.widget<Div>(hit).semantics!.properties.onIncrease!;
    await t.pumpWidget(root(359));
    increase();
    expect(changes, [0]);
    await t.pumpWidget(root(10, enabled: false));
    increase();
    await t.pumpWidget(root(40));
    await t.pumpWidget(const SizedBox.shrink());
    increase();
    expect(changes, [0]);
  });

  testWidgets('合成像素与选中的颜色一致，读屏可调节，禁用后不占用焦点', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var value = const HSVColor.fromAHSV(1, 210, .35, 1);
    Widget frame(WinSpectrumShape shape, {bool enabled = true}) => WinStage.build(
      RepaintBoundary(
        key: key,
        child: StatefulBuilder(
          builder: (_, set) => SizedBox(
            height: 200,
            child: WinColorSpectrum(
              shape: shape,
              value: value,

              focusNode: focus,
              onChanged: enabled ? (next) => set(() => value = next) : null,
            ),
          ),
        ),
      ),
      width: 200,
    );
    final hit = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '色相与饱和度');
    for (final shape in WinSpectrumShape.values) {
      await t.pumpWidget(frame(shape));
      await t.pumpAndSettle();
      final image = await Pixels.read(t, key);
      const x = 160, y = 100;
      await t.tapAt(t.getTopLeft(find.byKey(key)) + const Offset(x + .5, y + .5));
      await t.pumpAndSettle();
      final actual = image.rgba.getUint32((y * image.width + x) * 4) >> 8;
      for (final shift in [0, 8, 16]) {
        expect((actual >> shift) & 255, closeTo((value.toColor().toARGB32() >> shift) & 255, 2));
      }
      final hue = value.hue;
      t.widget<Div>(hit).semantics!.properties.onIncrease!();
      await t.pumpAndSettle();
      expect(value.hue, (hue + 1) % 360);
      expect(focus.hasFocus, isTrue);
      await t.pumpWidget(frame(shape, enabled: false));
      await t.pumpAndSettle();
      expect(focus.canRequestFocus, isFalse);
      expect(t.widget<Div>(hit).semantics!.properties.onIncrease, isNull);
    }
    await t.pumpWidget(
      WinStage.build(SizedBox.square(dimension: 1, child: WinColorSpectrum(value: value, onChanged: null)), width: 1),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
