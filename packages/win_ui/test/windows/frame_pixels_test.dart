import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  testWidgets('触边光圈留在初触点，贴靠框从后方展开并淡出，任务栏只在拖动时被覆盖', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(800, 600);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final manager = WinWindowManager();
    addTearDown(manager.dispose);
    final window = manager.open(
      id: 'move',
      title: '移动',
      position: const .new(80, 60),
      size: const .new(450, 320),
      child: const ColoredBox(color: .new(0xffffffff)),
    );
    const work = Rect.fromLTWH(0, 0, 800, 560);
    await t.pumpWidget(
      WinStage.build(
        RepaintBoundary(
          key: key,
          child: WinWindowHost(
            manager: manager,
            workArea: work,
            background: const ColoredBox(color: .new(0xff102040)),
            foreground: const Align(
              alignment: .bottomCenter,
              child: SizedBox(
                height: 40,
                width: .infinity,
                child: ColoredBox(color: .new(0xff222222)),
              ),
            ),
          ),
        ),
        width: 800,
      ),
    );
    await t.pumpAndSettle();
    final mouse = await t.startGesture(const .new(250, 76), kind: .mouse);
    await mouse.moveTo(const .new(0, 320));
    await t.pump();
    await mouse.moveTo(const .new(0, 232));
    await t.pump(const .new(milliseconds: 100));
    var image = await Pixels.read(t, key);
    int red(int x, int y) => image.rgba.getUint8(4 * (y * image.width + x));
    expect(red(5, 320), inInclusiveRange(190, 225), reason: '光圈在初触点上方绘制');
    image.check(5, 365, 0xffffff);
    expect(red(75, 195), greaterThan(16), reason: '预览框从触边处展开');
    image.check(300, 80, 0x102040);
    await t.pump(const .new(milliseconds: 130));
    image = await Pixels.read(t, key);
    image.check(5, 320, 0xffffff);
    image.check(168, 341, 0xffffff);
    final full = red(300, 80);
    expect(full, inInclusiveRange(24, 28));
    expect(red(392, 80), greaterThan(full), reason: '预览框的右侧内缩 7 像素，细边位于框内');
    expect(red(393, 80), lessThan(16), reason: '投影只画在框外');
    image.check(430, 80, 0x102040);
    await mouse.moveTo(const .new(400, 590));
    await t.pump();
    await t.pump(const .new(milliseconds: 100));
    image = await Pixels.read(t, key);
    expect(red(300, 80), inExclusiveRange(16, full));
    image.check(400, 584, 0xffffff);
    await t.pump(const .new(milliseconds: 120));
    image = await Pixels.read(t, key);
    image.check(300, 80, 0x102040);
    await mouse.up();
    await t.pumpAndSettle();
    image = await Pixels.read(t, key);
    image.check(400, 584, 0x222222);
    final placed = window.boundsFor(work.size);
    expect(placed.top + window.titleBar.height, lessThanOrEqualTo(work.bottom));
    expect(placed.bottom, greaterThan(work.bottom));
    await t.dragFrom(placed.topLeft + const .new(170, 16), const .new(-150, -320), kind: .mouse);
    await t.pumpAndSettle();
    expect(window.boundsFor(work.size).topLeft, placed.topLeft + const .new(-150, -320));
  });

  testWidgets('左边任务栏使用工作区相对坐标；关闭动画时立即显示和撤下预览', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(800, 600);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final body = GlobalKey();
    final manager = WinWindowManager();
    addTearDown(manager.dispose);
    final window = manager.open(
      id: 'move',
      title: '移动',
      position: const .new(80, 60),
      size: const .new(450, 320),
      child: SizedBox.expand(key: body),
    );
    const work = Rect.fromLTWH(56, 0, 744, 600);
    await t.pumpWidget(
      WinStage.build(
        RepaintBoundary(
          key: key,
          child: WinWindowHost(
            manager: manager,
            workArea: work,
            background: const ColoredBox(color: .new(0xff102040)),
          ),
        ),
        width: 800,
        animations: false,
      ),
    );
    await t.pumpAndSettle();
    final client = find.byKey(body);
    final start = t.getTopLeft(client);
    final mouse = await t.startGesture(const .new(306, 76), kind: .mouse);
    await mouse.moveTo(const .new(20, 256));
    await t.pump();
    expect(t.getTopLeft(client), start + const .new(-250, 180));
    var image = await Pixels.read(t, key);
    image.check(60, 256, 0xffffff);
    expect(image.rgba.getUint8(4 * (80 * image.width + 400)), inInclusiveRange(24, 28));
    await mouse.moveTo(const .new(105, 256));
    await t.pump();
    image = await Pixels.read(t, key);
    image.check(400, 80, 0x102040);
    await mouse.moveTo(const .new(56, 220));
    await mouse.up();
    await t.pumpAndSettle();
    expect(window.mode, WinWindowMode.left);
    expect(window.boundsFor(work.size), const Rect.fromLTWH(0, 0, 372, 600));
    expect(t.getRect(client).left, work.left + 1);
  });

  testWidgets('125% 程序定位到右下角时，不因位置和尺寸同时进位切掉一像素的边框', (t) async {
    t.view.devicePixelRatio = 1.25;
    t.view.physicalSize = const .new(1000, 750);
    addTearDown(t.view.reset);
    final manager = WinWindowManager();
    addTearDown(manager.dispose);
    final key = GlobalKey();
    final window = manager.open(
      id: 'fit',
      title: '右下',
      position: const .new(600, 500),
      size: const .new(343.6, 208.4),
      child: SizedBox.expand(key: key),
    );
    await t.pumpWidget(WinStage.build(WinWindowHost(manager: manager), width: 800));
    await t.pumpAndSettle();
    final client = t.getRect(find.byKey(key));
    expect(client.right * 1.25, closeTo(999, .0001));
    expect(client.bottom * 1.25, closeTo(749, .0001));
    final start = client.topLeft + const .new(100, -14);
    final mouse = await t.startGesture(start, kind: .mouse);
    await mouse.moveBy(const .new(8, 8));
    await t.pump();
    expect(t.getRect(find.byKey(key)), client.shift(const .new(8, 8)));
    await mouse.cancel();
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(key)), client);
    expect(window.boundsFor(const .new(800, 600)).bottomRight, const Offset(800, 600));
  });

  testWidgets('175% 三列平铺共享物理边界，恢复后不修改用户的逻辑尺寸', (t) async {
    const ratio = 1.75;
    const size = Size(1000, 384);
    t.view.devicePixelRatio = ratio;
    t.view.physicalSize = size * ratio;
    addTearDown(t.view.reset);
    final manager = WinWindowManager();
    addTearDown(manager.dispose);
    final windows = [
      for (var i = 0; i < 3; i++)
        manager.open(
          id: i,
          title: '平铺 $i',
          child: SizedBox.expand(key: ValueKey(i)),
        ),
    ];
    final saved = windows.first.boundsFor(size);
    await t.pumpWidget(WinStage.build(WinWindowHost(manager: manager), width: size.width));
    expect(manager.currentWorkspace.arrange(.sideBySide, size), isTrue);
    await t.pumpAndSettle();
    final clients = [for (var i = 0; i < 3; i++) t.getRect(find.byKey(ValueKey(i)))]
      ..sort((a, b) => a.left.compareTo(b.left));
    expect(clients.first.left * ratio, closeTo(1, .0001));
    expect((size.width - clients.last.right) * ratio, closeTo(1, .0001));
    for (var i = 1; i < clients.length; i++) {
      // 两个相邻窗口各有自己的一像素边框，不多留白也不互相覆盖。
      expect((clients[i].left - clients[i - 1].right) * ratio, closeTo(2, .0001));
    }
    expect(manager.currentWorkspace.undoArrangement(), isTrue);
    expect(windows.first.boundsFor(size), saved);
  });

  testWidgets('175% 奇数尺寸对话框在拖动后保持单像素外框', (t) async {
    const ratio = 1.75;
    t.view.devicePixelRatio = ratio;
    t.view.physicalSize = const Size(640, 344) * ratio;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: WinStage.build(
          Builder(
            builder: (context) => WinButton(
              onTap: (_) => WinDialog.show<void>(
                context,
                width: 301,
                builder: (_) => const WinDialog(title: '移动', child: SizedBox(height: 43)),
              ),
              child: '打开',
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byType(WinButton));
    await t.pumpAndSettle();
    for (final delta in [Offset.zero, const Offset(31.25, 17.75)]) {
      if (delta != .zero) {
        await t.drag(find.winText('移动'), delta, kind: .mouse);
        await t.pumpAndSettle();
      }
      final rect = t.getRect(find.byType(WinDialog));
      final image = await Pixels.read(t, key);
      int px(double logical) => (logical * ratio + 1e-10).round();
      for (final (x, y, dx, dy) in [
        (px(rect.left), px(rect.center.dy), 1, 0),
        (px(rect.right) - 1, px(rect.center.dy), -1, 0),
        (px(rect.center.dx), px(rect.top), 0, 1),
        (px(rect.center.dx), px(rect.bottom) - 1, 0, -1),
      ]) {
        image.check(x, y, 0xadadad);
        image.check(x + dx, y + dy, 0xffffff);
      }
    }
  });

  for (final ratio in [1.0, 1.25, 1.5, 1.75, 2.0]) {
    testWidgets('移动已缓存的窗口 ${ratio}x：外框和客户区框线锐利、平移不重排', (t) async {
      const size = Size(640, 344);
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = size * ratio;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      final manager = WinWindowManager();
      addTearDown(manager.dispose);
      var layouts = 0;
      final window = manager.open(
        id: 'frame',
        title: '测试',
        position: const .new(19, 21),
        size: const .new(343.5, 208.5),
        child: LayoutBuilder(
          key: const ValueKey('client'),
          builder: (_, _) {
            layouts++;
            return const Padding(
              padding: .fromLTRB(13.3, 16.4, 9.1, 0),
              child: Align(alignment: .topLeft, child: WinInput()),
            );
          },
        ),
      );
      await t.pumpWidget(
        WinStage.build(
          RepaintBoundary(
            key: key,
            child: Padding(
              padding: const .only(left: 2.3, top: 5.7),
              child: WinWindowHost(manager: manager),
            ),
          ),
          width: size.width,
        ),
      );
      await t.pumpAndSettle();
      final count = layouts;
      int px(double logical) => (logical * ratio + 1e-10).round();
      Future<void> verify() async {
        final p = await Pixels.read(t, key);
        final client = t.getRect(find.byKey(const ValueKey('client')));
        final input = t.getRect(find.byType(WinInput));
        for (final v in [client.left, client.right, client.top, client.bottom]) {
          expect(v * ratio, closeTo(px(v), .0001), reason: '客户区不能从半个物理像素开始');
        }
        final x = px(client.center.dx);
        final y = px(client.center.dy);
        final top = px(client.top) - px(window.titleBar.height) - 1;
        for (final (a, b, dx, dy) in [
          (px(client.left) - 1, y, 1, 0),
          (px(client.right), y, -1, 0),
          (x, top, 0, 1),
          (x, px(client.bottom), 0, -1),
        ]) {
          p.check(a, b, 0x6f6f6f);
          p.check(a + dx, b + dy, 0xffffff);
        }
        for (final (a, b, dx, dy) in [
          (px(input.left), px(input.center.dy), 1, 0),
          (px(input.right) - 1, px(input.center.dy), -1, 0),
          (x, px(input.top), 0, 1),
          (x, px(input.bottom) - 1, 0, -1),
        ]) {
          p.check(a, b, 0x7a7a7a);
          p.check(a + dx, b + dy, 0xffffff);
          p.check(a - dx, b - dy, 0xffffff);
        }
      }

      await verify();
      for (final delta in [1.0, 2.0, 3.0]) {
        window.setBounds(.fromLTWH(19 + delta, 21 + delta, 343.5, 208.5));
        await t.pumpAndSettle();
        expect(layouts, count);
        await verify();
      }

      // 把同一扇窗拖出左边缘，再每次移动一个物理像素，检验坐标与边框厚度而非仅检查句柄。
      final client = find.byKey(const ValueKey('client'));
      final initial = t.getRect(client);
      final start = initial.topLeft + const .new(117, -15);
      final mouse = await t.startGesture(start, kind: .mouse);
      // 起始窗框本身可能取整过，计算抓点时不能把这个取整误差再叠加一次。
      await mouse.moveTo(start + .new(-89.4 / ratio, 0));
      await t.pump();
      expect((t.getRect(client).left - initial.left) * ratio, closeTo(-89, .0001));
      for (final dx in [-90, -91, -92]) {
        await mouse.moveTo(start + .new(dx / ratio, 0));
        await t.pump();
        final box = t.getRect(client);
        expect((box.left - initial.left) * ratio, closeTo(dx, .0001));
        expect(box.left, lessThan(0));
        expect(layouts, count);
      }
      final moved = t.getRect(client);
      await mouse.up();
      await t.pumpAndSettle();
      expect(t.getRect(client), moved);
      expect(layouts, count);
      final p = await Pixels.read(t, key);
      p.check(px(moved.right), px(moved.center.dy), 0x6f6f6f);
      p.check(px(moved.right) - 1, px(moved.center.dy), 0xffffff);
    });
  }
}
