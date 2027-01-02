import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  testWidgets('同屏局部对比度互不污染，按住跨区滑选时交换对比度只更新材质，松手仍由起手组件提交', (tester) async {
    final events = <String>[];
    Widget controls(String id) {
      final model = ValueNotifier(0);
      addTearDown(model.dispose);
      return SizedBox(
        width: 268,
        child: Column(
          mainAxisSize: .min,
          children: [
            Button(variant: .flat, child: id),
            const SizedBox(height: 14),
            ButtonGroup<int>.single(
              block: true,
              modelValue: model,
              onChanged: (value) => events.add('$id:$value'),
              children: [
                .new(value: 0, label: '$id-0'),
                .new(value: 1, label: '$id-1'),
              ],
            ),
          ],
        ),
      );
    }

    final left = controls('L');
    final right = controls('R');
    Components.instance = const IosComponents(version: .ios26);
    Widget host({required bool leftContrast}) => App(
      child: Directionality(
        textDirection: .ltr,
        child: Row(
          mainAxisAlignment: .spaceEvenly,
          children: [
            MediaQuery(
              data: .new(highContrast: leftContrast),
              child: left,
            ),
            MediaQuery(
              data: .new(highContrast: !leftContrast),
              child: right,
            ),
          ],
        ),
      ),
    );

    Finder label(String name) => find.byWidgetPredicate((w) => w is Div && w.child == name);
    final buttons = find.descendant(
      of: find.byType(Button),
      matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
    );
    final lens = find.byWidgetPredicate(
      (w) => w is Div && w.style?.gradient != null && w.style?.backdropFilter != null,
    );
    await tester.pumpWidget(host(leftContrast: true));
    await tester.pumpAndSettle();
    final a = tester.renderObject<RenderDiv>(buttons.first);
    final b = tester.renderObject<RenderDiv>(buttons.last);
    expect(a.committedResolvedStyle.box.backdropFilter, isNull);
    expect(b.committedResolvedStyle.box.backdropFilter, isNotNull);

    final drag = await tester.startGesture(tester.getCenter(label('R-0')));
    await drag.moveTo(tester.getCenter(label('R-1')).translate(0, -110));
    await tester.pumpAndSettle();
    expect(lens, findsOneWidget);
    await tester.pumpWidget(host(leftContrast: false));
    await tester.pumpAndSettle();
    expect(tester.renderObject(buttons.first), same(a));
    expect(tester.renderObject(buttons.last), same(b));
    expect(a.committedResolvedStyle.box.backdropFilter, isNotNull);
    expect(b.committedResolvedStyle.box.backdropFilter, isNull);
    expect(lens, findsNothing);
    expect(events, isEmpty);

    await drag.up();
    await tester.pumpAndSettle();
    expect(events, ['R:1']);
    expect(tester.widget<Div>(label('L-0')).selected, isTrue);
    expect(tester.widget<Div>(label('R-1')).selected, isTrue);

    // 反向切换时，已在跟随的高对比度底板应当原地抬起，取消手势不能提交预览值。
    final back = await tester.startGesture(tester.getCenter(label('R-1')));
    await back.moveTo(tester.getCenter(label('R-0')).translate(0, 110));
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
    await tester.pumpWidget(host(leftContrast: true));
    await tester.pumpAndSettle();
    expect(lens, findsOneWidget);
    expect(tester.getCenter(lens).dx, closeTo(tester.getCenter(label('R-0')).dx, 2));
    await back.cancel();
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
    expect(events, ['R:1']);
    expect(tester.widget<Div>(label('R-1')).selected, isTrue);
  });
}
