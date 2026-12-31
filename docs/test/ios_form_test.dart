import 'package:core_widgets/cores.dart' show RenderDiv;
import 'package:docs/examples/ios_ui/choice.dart';
import 'package:docs/examples/ios_ui/form.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('iOS 半选与全选联动，增加人数不改变票种', (tester) async {
    await tester.preview(iosChoice(), height: 520);
    final all = tester.renderObject<RenderDiv>(
      find.byType(Checkbox<String>).first,
    );
    expect(all.semantics!.properties.mixed, isTrue);
    await tester.tapLabel('Select all');
    expect(all.semantics!.properties.checked, isTrue);
    await tester.tapLabel('Meal');
    expect(all.semantics!.properties.mixed, isTrue);
    await tester.tapLabel('Basic');
    final center = tester.getCenter(find.byType(IosStepper));
    await tester.tapAt(center.translate(23, 0));
    await tester.pumpAndSettle();
    expect(tester.label('3'), findsWidgets);
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .modelValue!
          .value,
      'basic',
    );
  });

  testWidgets('iOS 表单校验、纠错、保存和重置', (tester) async {
    await tester.preview(iosForm(), height: 410);
    await tester.tapLabel('Save');
    expect(tester.label('Enter a name'), findsWidgets);
    final field = find.byType(IosTextField);
    await tester.tap(field);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Ada');
    await tester.pumpAndSettle();
    expect(tester.label('Enter a name'), findsNothing);
    await tester.tapLabel('Save');
    expect(tester.label('Saved: Ada'), findsOneWidget);
    await tester.tapLabel('Reset');
    expect(tester.state<InputState>(field).text, '');
    expect(tester.label('Saved: Ada'), findsNothing);
  });
}
