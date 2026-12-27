import 'package:core_widgets/cores.dart' show Div, EventEngin, Scroll;
// 仅测试 binding 需要混入与生产入口相同的指针派发逻辑。
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:example/main.dart' show MainApp;
import 'package:example/main_event.dart' as standalone;
import 'package:flutter/gestures.dart' show kLongPressTimeout, kSecondaryMouseButton;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  final target = find.byKey(ValueKey('event-box'));

  Future<void> checkSecondaryTapAndLongPress(WidgetTester tester) async {
    await tester.tap(target, kind: .mouse, buttons: kSecondaryMouseButton);
    await tester.pump();
    expect(find.text('右键 1 次'), findsOneWidget);
    expect(find.text('长按 0 次'), findsOneWidget);

    final press = await tester.startGesture(tester.getCenter(target));
    await tester.pump(kLongPressTimeout);
    expect(find.text('长按 1 次'), findsOneWidget);
    await press.up();
    await tester.pump();
    expect(find.text('右键 1 次'), findsOneWidget);
    expect(find.text('长按 1 次'), findsOneWidget);
  }

  testWidgets('独立入口无 Div 或 Scroll，矩形分别接收点击、右键和长按', (tester) async {
    standalone.main();
    await tester.pumpAndSettle();
    expect(EventEngin.ownsView(tester.view.viewId), isTrue);
    expect(find.byType(Div), findsNothing);
    expect(find.byType(Scroll), findsNothing);
    final box = tester.renderObject<RenderBox>(target);
    final input = EventEngin.of(box)!;
    final tap = await tester.startGesture(tester.getTopLeft(target) + Offset(4, 4));
    expect(input.pressVisible, isTrue);
    expect(find.text('点击 0 次'), findsOneWidget);
    await tap.up();
    await tester.pump(Duration(milliseconds: 100));
    expect(input.pressVisible, isFalse);
    await checkSecondaryTapAndLongPress(tester);
    expect(find.text('点击 1 次'), findsOneWidget);
    await tester.tap(target);
    await tester.pump();
    expect(find.text('点击 2 次'), findsOneWidget);
    expect(EventEngin.of(tester.renderObject(target)), same(input));

    await tester.pumpWidget(SizedBox.shrink());
    expect(EventEngin.of(box), isNull);
    expect(EventEngin.ownsView(tester.view.viewId), isFalse);
  });

  testWidgets('从首页进入色块示例，默认输入支持点击、右键、长按和返回', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MainApp());
    await tester.pumpAndSettle();
    final entry = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == 'RenderBox 事件');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(EventEngin.ownsView(tester.view.viewId), isFalse);
    await tester.tap(target, kind: .mouse);
    await tester.pump();
    await checkSecondaryTapAndLongPress(tester);
    expect(find.text('点击 1 次'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('back')));
    await tester.pumpAndSettle();
    expect(target, findsNothing);
    expect(entry, findsOneWidget);
  });
}
