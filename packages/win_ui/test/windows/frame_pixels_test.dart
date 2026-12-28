import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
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
        await t.drag(find.text('移动'), delta, kind: .mouse);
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
    });
  }
}
