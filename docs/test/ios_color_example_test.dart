import 'package:core_widgets/cores.dart' show Div;
import 'package:docs/examples/ios_ui/color_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('窄屏取色：直接拖动选色，色井取消和确认与内嵌面板同步', (tester) async {
    await tester.preview(iosColorPicker(), height: 524);
    Finder plane(String label) => find.byWidgetPredicate(
      (w) =>
          w is Div &&
          w.semantics?.properties.label == label &&
          w.semantics?.properties.slider == true,
    );
    expect(tester.label('#7841D9'), findsOneWidget);
    final switcher = tester.getCenter(tester.label('Grid'));
    await tester.tapLabel('Sliders');
    expect(tester.getCenter(tester.label('Grid')), switcher);
    expect(find.byType(CupertinoSlider), findsNWidgets(4));
    await tester.tapLabel('Grid');
    final grid = tester.getRect(plane('Grid'));
    final stroke = await tester.startGesture(grid.center);
    await stroke.moveTo(
      grid.topRight.translate(-grid.width * .05, grid.height * .06),
    );
    await tester.pump();
    expect(tester.label('#7841D9'), findsOneWidget);
    await stroke.up();
    await tester.pumpAndSettle();
    expect(tester.label('#000000'), findsOneWidget);
    for (final confirm in [false, true]) {
      await tester.tapAt(tester.getCenter(find.byType(CupertinoColorWell)));
      await tester.pumpAndSettle();
      final spectrum = tester.getRect(plane('Spectrum').last);
      final drag = await tester.startGesture(spectrum.center);
      await drag.moveTo(spectrum.topLeft.translate(-14, -20));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      await tester.tapLabel(confirm ? 'Done' : 'Cancel');
      expect(plane('Spectrum'), findsNothing);
      expect(tester.label(confirm ? '#FFFFFF' : '#000000'), findsOneWidget);
    }
    expect(
      tester.state<InputState>(find.byType(CupertinoTextField)).text,
      'FFFFFF',
    );
  });
}
