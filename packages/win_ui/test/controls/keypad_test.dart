import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  testWidgets('按键等分、末行补空、RTL、禁用和按住退格均保持独立命中区', (t) async {
    final taps = <int>[];
    Finder key(int i) => find.byKey(ValueKey(i));
    Future<void> build({bool narrow = false}) async {
      await t.pumpWidget(
        WinStage.build(
          SizedBox(
            height: 102,
            child: WinUniformGrid(
              columns: 3,
              spacing: 2,
              children: [
                for (int i = 0; i < 5; i++)
                  WinKeycap(
                    key: ValueKey(i),
                    tone: WinKeyTone.values[i % 3],
                    onPressed: i == 1 ? null : () => taps.add(i),
                    repeat: i == 4,
                    child: i == 4 ? const WinIcon(.backspace) : '$i',
                  ),
              ],
            ),
          ),
          width: narrow ? 160 : 304,
          rtl: narrow,
          dark: narrow,
        ),
      );
      await t.pumpAndSettle();
    }

    await build();
    expect(t.getSize(key(1)), const Size(100, 50));
    expect(t.getTopLeft(key(3)) - t.getTopLeft(key(0)), const Offset(0, 52));
    expect(t.getTopLeft(key(4)) - t.getTopLeft(key(1)), const Offset(0, 52));
    await t.tap(key(1));
    await t.tap(key(2));
    await t.pumpAndSettle();
    expect(taps, [2]);
    final ptr = await t.startGesture(t.getCenter(key(4)));
    await t.pump(const Duration(milliseconds: 510));
    await ptr.up();
    await t.pumpAndSettle();
    expect(taps, [2, 4, 4]);
    await build(narrow: true);
    expect(t.getSize(key(0)), const Size(52, 50));
    expect(t.getTopLeft(key(0)).dx - t.getTopLeft(key(1)).dx, 54);
    await t.tap(key(0));
    await t.pumpAndSettle();
    expect(taps.last, 0);
  });
}
