import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  late WinWindowManager manager;
  late WinWorkspace desk;
  const area = Size(1281, 721);
  var serial = 0;
  setUp(() {
    manager = WinWindowManager();
    desk = manager.currentWorkspace;
  });
  tearDown(() => manager.dispose());

  WinWindow open({bool fixed = false, Size minimum = const Size(280, 140)}) => manager.open(
    id: serial++,
    title: '窗口 $serial',
    child: const SizedBox(),
    resizable: !fixed,
    position: const Offset(75, 47),
    size: const Size(467, 320),
    minimumSize: minimum,
  );

  test('一组排列只更新一次，不改变打开顺序、焦点、最小化和置顶；撤销还原贴靠前的尺寸', () {
    final a = open();
    final original = a.boundsFor(area);
    a.maximize();
    final b = open()..minimize();
    final tool = open(fixed: true);
    final c = open()
      ..arrange(.bottomRight)
      ..alwaysOnTop = true;
    a.activate();
    final z = manager.stack.toList();
    final mru = manager.recent;
    var calls = 0;
    manager.addListener(() => calls++);
    expect(desk.canArrange(.sideBySide, area), true);
    expect(calls, 0);
    expect(desk.arrange(.sideBySide, area), true);
    expect(calls, 1);
    expect(manager.active, a);
    expect(manager.stack, z);
    expect(manager.recent, mru);
    expect(c.boundsFor(area).left, 0);
    expect(c.boundsFor(area).right, a.boundsFor(area).left);
    expect(a.boundsFor(area).bottomRight, const Offset(1281, 721));
    expect(b.minimized, true);
    expect(tool.boundsFor(area), original);
    expect(desk.lastLayout, WinWindowLayout.sideBySide);
    expect(desk.arrange(.stacked, const Size(640, 270)), false);
    expect(desk.lastLayout, WinWindowLayout.sideBySide);
    expect(calls, 1);
    expect(desk.undoArrangement(), true);
    expect(calls, 2);
    expect(desk.undoArrangement(), false);
    expect(desk.lastLayout, isNull);
    expect(a.maximized, true);
    expect(c.mode, WinWindowMode.bottomRight);
    a.restore();
    expect(a.boundsFor(area), original);
  });

  test('层叠顺序与标题高度一致，撤销不复活已关闭窗口、不覆盖此后手动更改或跨桌面重排', () {
    final one = open(), two = open(), three = open(), four = open(), five = open()..onEveryWorkspace = true;
    expect(desk.arrange(.cascade, area), true);
    expect(two.boundsFor(area).topLeft, const Offset(30, 30));
    expect(five.boundsFor(area).topLeft, const Offset(120, 120));
    final next = manager.createWorkspace(activate: false);
    one.close();
    two.moveTo(next);
    three.setBounds(const Rect.fromLTWH(3, 4, 370, 277));
    four.maximize();
    expect(next.arrange(.cascade, area), false);
    next.activate();
    expect(desk.undoArrangement(), false);
    expect(next.arrange(.stacked, area), true);
    expect(five.boundsFor(area).height, lessThan(400));
    expect(desk.lastLayout, isNull);
    desk.activate();
    expect(desk.undoArrangement(), false);
    expect(three.boundsFor(area), const Rect.fromLTWH(3, 4, 370, 277));
    expect(four.maximized, true);
    expect(manager.windows, hasLength(4));
    expect(next.close(), true);
    expect(next.lastLayout, isNull);
    expect(next.undoArrangement(), false);
  });

  test('最小尺寸大于均分时优先分配，缩放桌面的余数留在末行末列；难以容纳时不改动任何窗口', () {
    final one = open(minimum: const Size(805, 240));
    final two = open();
    const size = Size(1281.75, 720.5);
    expect(desk.arrange(.sideBySide, size), true);
    expect(one.boundsFor(size).left, two.boundsFor(size).right);
    expect(one.boundsFor(size).right, 1281.75);
    expect(one.boundsFor(size).width, greaterThanOrEqualTo(805));
    final snapshot = two.boundsFor(size);
    for (final invalid in [const Size(980, 400), Size.zero, Size.infinite, const Size(double.nan, 720)]) {
      expect(desk.arrange(.sideBySide, invalid), false);
      expect(two.boundsFor(size), snapshot);
    }
    two.minimize();
    expect(desk.undoArrangement(), true);
    expect(two.minimized, true);
    expect(desk.canArrange(.stacked, size), false);
    expect(desk.canArrange(.cascade, size), true);
  });

  test('随机工作区平铺后精确覆盖工作区，无越界、重叠或间隙', () {
    final random = Random(362);
    var passed = 0;
    for (var i = 0; i < 240; i++) {
      final size = Size(700 + random.nextInt(1000) + .25, 480 + random.nextInt(700) + .5);
      final items = List.generate(
        2 + random.nextInt(9),
        (_) => open(minimum: Size(110.0 + random.nextInt(240), 90.0 + random.nextInt(240))),
      );
      for (final layout in [WinWindowLayout.stacked, WinWindowLayout.sideBySide]) {
        final can = desk.canArrange(layout, size);
        expect(desk.arrange(layout, size), can);
        if (!can) continue;
        passed++;
        final rects = <Rect>[];
        var pixels = 0.0;
        for (final w in items) {
          final r = w.boundsFor(size);
          expect(rects.any(r.overlaps), false);
          expect(r.intersect(Offset.zero & size), r);
          pixels += r.width * r.height;
          rects.add(r);
        }
        expect(pixels, size.width * size.height);
        expect(desk.undoArrangement(), true);
      }
      for (final w in items) {
        w.close();
      }
    }
    expect(passed, greaterThan(220));
  });
}
