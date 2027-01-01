import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';
import '../support/pixels.dart';

void main() {
  Finder day(int n, {int m = 2}) => find.byKey(ValueKey('2024年$m月$n日'));
  final region = GlobalKey();
  late WinDateRange range;
  late List<WinDateRange> updates;

  Future<void> mount(WidgetTester t, {bool rtl = false, int? limit, int start = 15, int end = 15}) async {
    updates = [];
    range = .new(.new(2024, 2, start), .new(2024, 2, end));
    await t.pumpWidget(
      WinStage.build(
        RepaintBoundary(
          key: region,
          child: StatefulBuilder(
            builder: (context, set) => Div(
              style: .new(
                vars: {Tokens.picker: WinPickerThemeData(today: .new(2024, 2, 2), itemStyle: .new(height: 32))},
              ),
              child: WinRangeCalendar(
                selection: range,

                min: .new(2024, 1, 28),
                max: .new(2024, 3, 10),
                maxDays: limit,
                autofocus: true,

                onRangeChanged: (v) => set(() {
                  updates.add(v);
                  range = v;
                }),
              ),
            ),
          ),
        ),
        width: 335,
        rtl: rtl,
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> extend(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyDownEvent(.shiftLeft);
    await t.sendKeyEvent(key);
    await t.sendKeyUpEvent(.shiftLeft);
    await t.pumpAndSettle();
  }

  testWidgets('Shift 跨闰日选择保留活动端，向前收缩不丢锚点，普通翻页不提交', (t) async {
    await mount(t, start: 28, end: 28);
    await extend(t, .arrowRight);
    await extend(t, .arrowRight);
    expect(range.start, DateTime(2024, 2, 28));
    expect(range.end, DateTime(2024, 3, 1));
    expect(range.days, 3);
    await extend(t, .arrowLeft);
    expect(range.extent, DateTime(2024, 2, 29));
    await extend(t, .home);
    expect(range.anchor, DateTime(2024, 2, 28));
    expect(range.start, DateTime(2024, 2, 1));
    expect(range.days, 28);
    await t.sendKeyEvent(.pageDown);
    await t.pumpAndSettle();
    expect(updates, hasLength(4));
    await t.tap(day(5, m: 3));
    await t.pumpAndSettle();
    expect(range.days, 1);
    expect(range.anchor, DateTime(2024, 3, 5));
    await extend(t, .end);
    expect(range.end, DateTime(2024, 3, 10));
  });

  testWidgets('反向鼠标拖动仅预览，Esc、取消、移出不提交，松手只回调一次并含首尾', (t) async {
    await mount(t, limit: 6);
    for (var mode = 0; mode < 4; mode++) {
      final g = await t.startGesture(t.getCenter(day(22)), kind: .mouse);
      await g.moveTo(t.getCenter(day(12)));
      await t.pump();
      expect(updates, isEmpty);
      expect(t.widget<WinCommandButton>(day(17)).selected, isTrue);
      expect(t.widget<WinCommandButton>(day(16)).selected, isFalse);
      switch (mode) {
        case 0:
          await t.sendKeyEvent(.escape);
        case 1:
          await g.cancel();
        case 2:
          await g.moveBy(const Offset(-650, 0));
      }
      if (mode != 1) await g.up();
      await t.pumpAndSettle();
      expect(updates, hasLength(mode == 3 ? 1 : 0));
    }
    expect(range.days, 6);
    expect(range.anchor, DateTime(2024, 2, 22));
    expect(range.extent, DateTime(2024, 2, 17));
  });

  testWidgets('RTL 下 Shift 点击与物理向左键都从原锚点延伸，鼠标命中按镜像列计算', (t) async {
    await mount(t, rtl: true);
    await extend(t, .arrowLeft);
    expect(range.extent, DateTime(2024, 2, 16));
    await t.sendKeyDownEvent(.shiftLeft);
    await t.tap(day(20), kind: .mouse);
    await t.sendKeyUpEvent(.shiftLeft);
    await t.pumpAndSettle();
    expect(range.days, 6);
    final g = await t.startGesture(t.getCenter(day(8)), kind: .mouse);
    await g.moveTo(t.getCenter(day(11)));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect(range.anchor, DateTime(2024, 2, 8));
    expect(range.extent, DateTime(2024, 2, 11));
  });

  testWidgets('同周跨日期格的选区没有背景缝隙，五档缩放均覆盖分列边界', (t) async {
    addTearDown(t.view.reset);
    for (final dpr in [1.0, 1.25, 1.5, 1.75, 2.0]) {
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(600, 500) * dpr;
      await mount(t, start: 12, end: 18);
      final origin = t.getTopLeft(find.byKey(region));
      final r = t.getRect(day(14)).shift(-origin);
      final x = (r.right * dpr).round(), y = ((r.top + 4) * dpr).round();
      final pixels = await Pixels.read(t, region);
      final sample = pixels.rgba.getUint32((pixels.width * y + x - 4) * 4);
      expect(sample & 255, 255);
      expect(sample, isNot(0xffffffff));
      for (var n = x - 3; n <= x + 3; n++) {
        pixels.check(n, y, sample >> 8);
      }
    }
  });
}
