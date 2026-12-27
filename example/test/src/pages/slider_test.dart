import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('窄屏打开滑块示例，定位播放进度，拖动片段端点后提交', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await ScrollScope.reveal(tester.element(label('滑块')));
    await tester.tap(label('滑块'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Slider<double>).first);
    await tester.pumpAndSettle();
    expect(label('播放进度 · 50%'), findsOneWidget);
    expect(label('1.5×'), findsOneWidget);

    final range = find.byType(Slider<List<double>>);
    final thumb = find.descendant(of: range, matching: find.byKey(const ValueKey('slider-thumb-0')));
    final drag = await tester.startGesture(tester.getCenter(thumb));
    await drag.moveBy(const Offset(24, 0));
    await drag.moveTo(tester.getCenter(range));
    await tester.pump();
    expect(label('截取片段 · 20–80 秒'), findsOneWidget);
    await drag.up();
    await tester.pumpAndSettle();
    expect(label('截取片段 · 50–80 秒'), findsOneWidget);
  });
}
