import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: .ltr,
    child: Center(child: child),
  );

  testWidgets('水印覆盖正文但不拦截点击，相同内容不重绘，清空后移除画笔', (tester) async {
    var taps = 0;
    final child = Div(
      style: Style(width: 240, height: 120),
      event: Event(onTap: (_) => taps++),
    );
    final paint = find.descendant(of: find.byType(Watermark), matching: find.byType(CustomPaint));
    Future<CustomPainter?> show(Object? content) async {
      await tester.pumpWidget(host(Watermark(content: content, child: child)));
      return tester.widget<CustomPaint>(paint).foregroundPainter;
    }

    final first = (await show(['内部资料', '仅供参考']))!;
    expect(tester.getSize(paint), Size(240, 120));
    await tester.tap(find.byWidget(child));
    await tester.pump();
    expect(taps, 1);
    expect((await show(['内部资料', '仅供参考']))!.shouldRepaint(first), isFalse);
    expect((await show('更新'))!.shouldRepaint(first), isTrue);
    expect(await show(null), isNull);
  });
}
