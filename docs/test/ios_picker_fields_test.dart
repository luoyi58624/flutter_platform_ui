import 'package:core_widgets/flutter_widgets.dart';
import 'package:docs/examples/ios_ui/calendar.dart';
import 'package:docs/examples/ios_ui/picker_field.dart';
import 'package:docs/examples/ios_ui/time_picker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('iOS 窄屏切换日期时间、时钟和计时器', (tester) async {
    await tester.preview(iosTimePicker(), height: 346);
    await tester.tapLabel('01-01');
    expect(tester.label('2027-01-01 23:45'), findsOneWidget);
    await tester.tapLabel('Clock');
    await tester.tapLabel('PM');
    expect(tester.label('21:30:00'), findsOneWidget);
    await tester.tapLabel('Timer');
    expect(tester.label('0:25:00'), findsOneWidget);
  });

  testWidgets('iOS 工作日月历只接受可选日期', (tester) async {
    await tester.preview(iosCalendar(), height: 418);
    await tester.tap(tester.label('29').hitTestable());
    await tester.pumpAndSettle();
    expect(tester.label('2024-02-29'), findsOneWidget);
  });

  testWidgets('iOS 级联滚轮和字段独立，确认后才更新', (tester) async {
    await tester.preview(iosPickerField(), height: 490);
    await tester.tapLabel('Italy');
    expect(tester.label('Milan · Standard'), findsWidgets);
    await tester.tapLabel('Standard');
    expect(find.byType(ListWheelScrollView), findsNWidgets(3));
    await tester.tapLabel('First');
    await tester.tapLabel('Cancel');
    expect(tester.label('Milan · Standard'), findsWidgets);
    await tester.tapLabel('Standard');
    await tester.tapLabel('First');
    await tester.tapLabel('Done');
    expect(tester.label('Milan · First'), findsWidgets);
  });
}
