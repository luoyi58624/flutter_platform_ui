import 'package:core_widgets/flutter_widgets.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';

import '../../../test/support/pixels.dart';
import '../support/evidence.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  for (final dark in [false, true]) {
    testWidgets('进程整行悬停盖住所有资源底色，移出恢复、选中后不漏色（深色 $dark）', (t) async {
      final d = TaskFixture(t, dark: dark);
      await d.setup(running: true);
      const ratio = 1.75;
      t.view.physicalSize = t.view.physicalSize * ratio;
      t.view.devicePixelRatio = ratio;
      await d.settle();
      final row = d.row(DeskApp.explorer);
      final rect = t.getRect(row);
      final fields = ['name', 'status', 'cpu', 'memory', 'disk', 'network', 'power', 'trend'];
      // 靠近上缘取样，避开图标、文字、列分隔线和滚动条。
      final strip = Rect.fromLTWH(0, rect.top + 2, t.getRect(d.table).right, 1);
      final xs = [for (final field in fields) (t.getCenter(d.key('task-field-$field')).dx * ratio).round()];
      Future<List<int>> colors() async {
        final pixels = await Pixels.read(t, d.root, region: strip);
        return [for (final x in xs) pixels.rgba.getUint32(x * 4) >> 8];
      }

      final normal = await colors();
      expect(normal.skip(2), everyElement(isNot(normal.first)));
      final mouse = await t.createGesture(kind: .mouse);
      await mouse.addPointer(location: .zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(rect.center);
      await d.settle();
      if (!dark) await d.save('task-row-hover');
      final hover = dark ? 0x34414b : 0xe5f3ff;
      expect(await colors(), everyElement(hover));
      final resource = Offset(xs.last / ratio, rect.center.dy);
      await mouse.moveTo(resource);
      await d.settle();
      expect(await colors(), everyElement(hover));
      await mouse.moveTo(.zero);
      await d.settle();
      expect(await colors(), normal);
      await mouse.moveTo(resource);
      await mouse.down(resource);
      await mouse.up();
      await d.settle();
      expect(await colors(), everyElement(dark ? 0x2d567a : 0xb9dcfa));
      await mouse.moveTo(.zero);
      await t.pump(const .new(milliseconds: 2600));
      await d.settle();
      expect(await colors(), everyElement(dark ? 0x214865 : 0xcce8ff));
    });
  }
}
