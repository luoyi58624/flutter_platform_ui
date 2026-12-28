import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/ui.dart';

import '../../../test/support/pixels.dart';
import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';
import 'control_source.dart';

void main() {
  const ratios = [1.75, 1.0, 1.25, 1.5, 2.0];
  testWidgets('此电脑跨屏缩放：默认、全选、编辑和返回后字形保持原位', (t) async {
    final source = ControlSource();
    addTearDown(() => unawaited(source.updates.close()));
    final d = DeskHarness(t, Applications.build, machine: source, useHost: true);
    const size = Size(920, 580);
    await d.mount(size: size);
    d.session.launch(.explorer);
    final frame = d.key('host-address-frame');
    // 复用同一个窗口跨屏变更 DPI，不能依赖重建整个桌面来更新吸附位置。
    for (final ratio in ratios) {
      t.view.physicalSize = size * ratio;
      t.view.devicePixelRatio = ratio;
      await d.settle();
      final rect = t.getRect(frame);
      final label = t.getRect(find.descendant(of: frame, matching: DeskLabels.text('此电脑')));
      final x = (rect.left * ratio).round() - 6;
      final y = (rect.top * ratio).round() - 6;
      final region = Rect.fromLTWH(x / ratio, y / ratio, 154, 42);
      Future<Pixels> capture(String step) async {
        expect(t.getRect(frame), rect);
        if (ratio == 1.75) await Evidence.save(t, d.root, 'home-$step', region: region);
        return Pixels.read(t, d.root, region: region);
      }

      final normal = await capture('normal');
      await d.press(.keyL, ctrl: true);
      final selected = await capture('selected');
      await d.press(.end);
      final editing = await capture('edit');
      await d.press(.escape);
      final restored = await capture('restored');

      // 只取原标签内部的完整像素，不含末尾的插入符；四张图始终用同一组坐标。
      final left = (label.left * ratio).ceil() - x;
      final right = (label.right * ratio).floor() - x;
      final top = (label.top * ratio).ceil() - y;
      final bottom = (label.bottom * ratio).floor() - y;
      var ink = 0;
      for (var row = top; row < bottom; row++) {
        for (var col = left; col < right; col++) {
          final i = 4 * (row * normal.width + col);
          final value = normal.rgba.getUint8(i);
          if (value != editing.rgba.getUint8(i) || value != restored.rgba.getUint8(i)) {
            fail('${ratio}x 编辑或返回后字形偏移：($col, $row)');
          }
          // 蓝底白字的红通道与白底黑字相反。跳过反色时抗锯齿权重不同的边缘。
          final inverse = selected.rgba.getUint8(i);
          if (value < 16) ink++;
          if (value < 16 && inverse < 128 || value > 239 && inverse >= 128) {
            fail('${ratio}x 全选后字形偏移：($col, $row)');
          }
        }
      }
      expect(ink, greaterThan(0));
    }
  });

  for (final host in [true, false]) {
    final mode = host ? 'host' : 'explorer';
    for (final ratio in ratios) {
      testWidgets('$mode ${ratio}x 地址栏四边、路径悬停和编辑框共用同一物理边界', (t) async {
        final machine = ControlSource();
        addTearDown(() => unawaited(machine.updates.close()));
        final d = DeskHarness(t, Applications.build, machine: machine, useHost: host);
        await d.mount(size: const .new(1024, 640));
        t.view.physicalSize = t.view.physicalSize * ratio;
        t.view.devicePixelRatio = ratio;
        // 从进程“打开文件所在的位置”直达测试盘符，避免额外挂载主页和输入法。
        final window = d.session.launch(
          .explorer,
          file: host ? null : d.session.files.downloads,
          page: host ? r'D:\使用说明.txt' : null,
        );
        window.setBounds(const .fromLTWH(24.2, 32.45, 953.5, 560));
        await d.settle();
        final frame = d.key('$mode-address-frame');
        final rect = t.getRect(frame);
        final x = (rect.left * ratio).round();
        final y = (rect.top * ratio).round();
        final w = (rect.right * ratio).round() - x;
        final h = (rect.bottom * ratio).round() - y;
        final region = Rect.fromLTWH((x - 3) / ratio, (y - 3) / ratio, (w + 6) / ratio, (h + 6) / ratio);
        final shots = Rect.fromLTWH((x - 8) / ratio, (y - 8) / ratio, (w + 16) / ratio, (h + 16) / ratio);
        Future<void> check(int color, {int? hover}) async {
          expect(t.getRect(frame), rect);
          final p = await Pixels.read(t, d.root, region: region);
          // 不只检查边框色：四边的内外相邻像素都不能残留半透明描边。
          for (final i in [-1, 0, 1]) {
            final ink = i == 0 ? color : 0xffffff;
            for (final col in [w ~/ 2, w * 3 ~/ 4]) {
              p.check(3 + col, 3 + i, ink);
              p.check(3 + col, 2 + h - i, ink);
            }
            p.check(3 + i, 3 + h ~/ 2, ink);
            p.check(2 + w - i, 3 + h ~/ 2, ink);
          }
          if (hover != null) {
            for (final row in [-1, 0, 1, 2, h - 3, h - 2, h - 1, h]) {
              final outside = row < 0 || row >= h;
              final edge = row == 0 || row == h - 1;
              p.check(
                3 + hover,
                3 + row,
                outside
                    ? 0xffffff
                    : edge
                    ? color
                    : 0xd9ebf9,
              );
            }
          }
        }

        final crumbs = find.byType(WinBreadcrumb);
        final labels = find.descendant(of: crumbs, matching: DeskLabels.containing(RegExp('[一-龥]')));
        expect(labels, findsAtLeastNWidgets(2));
        double baseline(Finder label) {
          final box = t.renderObject<RenderBox>(label);
          return box.localToGlobal(.new(0, box.getDryBaseline(box.constraints, .alphabetic)!)).dy;
        }

        expect(baseline(labels.last), closeTo(baseline(labels.first), .001));
        final search = find.byType(WinInput).first;
        final other = t.getRect(search);
        expect(other.top, closeTo(rect.top, .001));
        expect(other.bottom, closeTo(rect.bottom, .001));
        final mouse = await t.createGesture(kind: .mouse);
        await mouse.addPointer(location: t.getCenter(labels.first));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(t.getCenter(labels.first));
        await d.settle();
        if (ratio == 1.75) await Evidence.save(t, d.root, '$mode-address-normal', region: shots);
        await check(0xa0a0a0, hover: (t.getCenter(labels.first).dx * ratio).round() - x);
        await mouse.moveTo(.zero);
        await d.press(.keyL, ctrl: true);
        if (ratio == 1.75) await Evidence.save(t, d.root, '$mode-address-edit', region: shots);
        await check(0x0078d7);
        if (host) {
          await d.type('?', enter: true);
          await check(0xbf2727);
        }
        await d.press(.escape);
        await check(0xa0a0a0);
      });
    }
  }
}
