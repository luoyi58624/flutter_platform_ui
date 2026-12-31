import 'package:core_widgets/cores.dart' as core show Menu;
import 'package:flutter/gestures.dart' show kPrimaryMouseButton, kSecondaryMouseButton;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  // 白底测量框外投影，而不是把截图裁到菜单边框。真实 Win10 的左、上边没有灰边，
  // 右、下五列约衰减 44%、33%、17%、6%、1%；允许光栅后端差几个色阶。
  const levels = [142, 171, 212, 241, 252, 255, 255];
  const items = <MenuItem>[.new(title: '打开'), .new(title: '复制'), .new(title: '粘贴')];
  const target = SizedBox(width: 80, height: 28);
  for (final dpr in [1.0, 1.25, 1.75, 3.0]) {
    testWidgets('Win10 右键和下拉菜单的阴影向右下延伸，厚度不随 ${dpr}x 缩放', (t) async {
      final key = GlobalKey();
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(480, 240) * dpr;
      addTearDown(t.view.reset);
      final previous = debugDisableShadows;
      try {
        debugDisableShadows = false;
        for (final shell in [true, false]) {
          await t.pumpWidget(
            RepaintBoundary(
              key: key,
              child: WinStage.build(
                ColoredBox(
                  color: const .new(0xffffffff),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 40,
                        top: 24,
                        child: shell
                            ? const WinContextMenu(items: items, child: target)
                            : const WinPopupMenu(items: items, child: target),
                      ),
                    ],
                  ),
                ),
                width: 480,
              ),
            ),
          );
          await t.pumpAndSettle();
          await t.tapAt(const .new(64, 36), kind: .mouse, buttons: shell ? kSecondaryMouseButton : kPrimaryMouseButton);
          await t.pumpAndSettle();
          final bounds = t.getRect(find.byType(core.Menu));
          final pixels = await Pixels.read(t, key);
          final x = (bounds.center.dx * dpr).round();
          final y = (bounds.center.dy * dpr).round();
          final left = (bounds.left * dpr).round();
          final right = (bounds.right * dpr).round();
          final top = (bounds.top * dpr).round();
          final bottom = (bounds.bottom * dpr).round();
          final edge = shell ? 0xa0a0a0 : 0xcccccc;
          pixels.check(left, y, edge);
          pixels.check(x, top, edge);
          pixels.check(right - 1, y, edge);
          pixels.check(x, bottom - 1, edge);
          void shadow(int col, int row, int level) {
            final offset = (row * pixels.width + col) * 4;
            expect(pixels.rgba.getUint8(offset), closeTo(level, 3), reason: 'shell=$shell ($col, $row)');
          }

          for (final (i, level) in levels.indexed) {
            pixels.check(left - 1 - i, y, 0xffffff);
            pixels.check(x, top - 1 - i, 0xffffff);
            shadow(right + i, y, level);
            shadow(x, bottom + i, level);
          }
          await t.sendKeyEvent(.escape);
          await t.pumpAndSettle();
          expect(find.byType(core.Menu), findsNothing);
        }
      } finally {
        debugDisableShadows = previous;
      }
    }, variant: TargetPlatformVariant.only(.windows));
  }
}
