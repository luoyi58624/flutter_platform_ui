import 'package:android_ui/src/components/data/progress/index.dart' show AndroidProgressState;
import 'package:android_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/host.dart';

void main() {
  testWidgets('确定进度沿用主色和基础绘制，读屏百分比与规范化读数一致', (tester) async {
    ProgressValue? read;
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 200,
          child: Div(
            semantics: .new(mergeDescendants: true, label: '上传'),
            child: Progress(
              value: 3,
              max: 4,
              buffer: 3.5,
              contentBuilder: (_, value) {
                read = value;
                return SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    final (color, track, _) = tester.state<AndroidProgressState>(find.byType(Progress)).colors;
    expect(color, const Color(0xff6200ee));
    expect(track.a, closeTo(.24, .001));
    expect(read!.percentage, 75);
    expect(find.bySemanticsLabel('上传'), findsOneWidget);
    expect(tester.getSemantics(find.byType(Progress)).getSemanticsData().value, '75%');
  });

  testWidgets('仅 RTL 条形采用反向轨道，尾部内容仍按布局方向排版，圆环不反转', (tester) async {
    const label = ValueKey('readout');
    final bar = SizedBox(
      width: 200,
      child: Progress(value: 35, buffer: 50, contentBuilder: (_, _) => SizedBox(key: label, width: 24)),
    );
    final progress = find.byType(Progress);
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(AndroidTestHost.build(Directionality(textDirection: direction, child: bar)));
      expect(tester.widget<Progress>(progress).reverse, isNull);
      final track = tester.getRect(progress);
      final readout = tester.getRect(find.byKey(label));
      expect(direction == .rtl ? readout.left - track.left : track.right - readout.right, 0);
    }
    await tester.pumpWidget(AndroidTestHost.build(Progress.circle(value: 35), direction: .rtl));
    expect(tester.widget<Progress>(progress).reverse, isFalse);
  });

  testWidgets('圆环尺寸和明暗主题可覆盖，不确定进度持续绘制但不重建内容', (tester) async {
    var builds = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        Progress.circle(
          contentBuilder: (_, _) {
            builds++;
            return SizedBox();
          },
        ),
        brightness: .dark,
      ),
    );
    expect(tester.getSize(find.byType(Progress)), Size(40, 40));
    expect(tester.widget<Progress>(find.byType(Progress)).shape, ProgressShape.circle);
    await tester.pump(Duration(milliseconds: 800));
    expect(builds, 1);
    await tester.pumpWidget(
      AndroidTestHost.build(Progress.circle(value: 120, style: Style(width: 64, height: 64), color: Color(0xff123456))),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Progress)), Size(64, 64));
    expect(tester.getSemantics(find.byType(Progress)).value, '100%');
  });
}
