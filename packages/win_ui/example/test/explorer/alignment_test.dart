import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_ui/win_ui.dart';

import '../../../test/support/pixels.dart';
import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  for (final (ratio, dark) in [(1.0, false), (1.25, false), (1.5, false), (1.75, false), (2.0, false), (1.75, true)]) {
    testWidgets('快速访问 ${(ratio * 100).round()}% 缩放下相邻选中与悬停行贴合，交界处没有白缝或鼠标死区（深色 $dark）', (t) async {
      final d = DeskHarness(t, ExplorerApp.open, dark: dark);
      await d.mount();
      t.view.physicalSize = t.view.physicalSize * ratio;
      t.view.devicePixelRatio = ratio;
      d.session.launch(.explorer);
      await d.settle();
      final model = (d.window.child as ExplorerApp).model;
      final rows = model.rows.where((e) => !e.folder).map((e) => d.key('file-${e.id}')).toList();

      final upper = t.getRect(rows.first);
      final lower = t.getRect(rows[1]);
      final mouse = await t.createGesture(kind: .mouse);
      await mouse.addPointer(location: .zero);
      addTearDown(mouse.removePointer);
      await mouse.down(upper.center);
      await mouse.up();
      await d.settle();
      await mouse.moveTo(lower.center);
      await d.settle();
      if (!dark && ratio == 1.75) await d.save('explorer-adjacent');
      expect(upper.bottom, closeTo(lower.top, .001));
      await mouse.moveTo(lower.topCenter + const .new(0, .1));
      await d.settle();
      final x = ((lower.left + 3) * ratio).round();
      final join = (lower.top * ratio + 1e-10).round();
      // 只回读交界处四个物理像素。顶部两点属于选中行，底部两点属于悬停行。
      final pixels = await Pixels.read(
        t,
        d.root,
        region: .fromLTWH(x / ratio, (join - 2) / ratio, 1 / ratio, 4 / ratio),
      );
      pixels.check(0, 0, dark ? 0x214865 : 0xcce8ff);
      pixels.check(0, 1, dark ? 0x429ce3 : 0x99d1ff);
      pixels.check(0, 2, dark ? 0x406588 : 0xcce8ff);
      pixels.check(0, 3, dark ? 0x34414b : 0xe5f3ff);
    });
  }

  for (final scale in [1.0, 1.5]) {
    testWidgets('快速访问在 $scale 倍文字下，最近文件图标、名称、路径与整个高亮框同心', (t) async {
      final d = DeskHarness(t, ExplorerApp.open);
      await d.mount(scale: scale);
      final s = d.session;
      s.launch(.explorer);
      await d.settle();
      final model = (d.window.child as ExplorerApp).model;
      final recent = model.rows.where((item) => !item.folder).toList();
      expect(recent.length, greaterThan(3));
      final first = recent.first;
      await d.click(d.key('file-${first.id}'));
      expect(model.selected, [first]);
      await d.save(scale == 1 ? 'explorer-recent' : 'explorer-recent-large');
      final offsets = <double>[];
      double? nameX, pathX;
      for (final item in recent) {
        final row = d.key('file-${item.id}');
        expect(row, findsOne);
        final rect = t.getRect(row);
        final icon = find.descendant(of: row, matching: find.byType(ShellIcon));
        final label = find.descendant(of: row, matching: DeskLabels.text(model.display(item)));
        final path = find.descendant(of: row, matching: DeskLabels.text(item.parent!.path));
        nameX ??= t.getTopLeft(label).dx;
        pathX ??= t.getTopLeft(path).dx;
        expect(t.getTopLeft(label).dx, closeTo(nameX, .1));
        expect(t.getTopLeft(path).dx, closeTo(pathX, .1));
        for (final part in [icon, label, path]) {
          final r = t.getRect(part);
          offsets.add(r.center.dy - rect.center.dy);
          expect(r.top, greaterThanOrEqualTo(rect.top));
          expect(r.bottom, lessThanOrEqualTo(rect.bottom));
        }
      }
      expect(offsets, everyElement(closeTo(0, .51)), reason: '相对整行中心的垂直偏移（图标、文件名、路径）');
      expect(offsets, hasLength(recent.length * 3));
      await d.click(d.key('file-${s.files.documents.id}'), twice: true);
      expect(find.byType(WinDetailsView), findsOne);
      final file = model.rows.firstWhere((entry) => !entry.folder);
      final row = d.key('file-${file.id}');
      final center = t.getCenter(row);
      final icon = find.descendant(of: row, matching: find.byType(ShellIcon));
      final name = find.descendant(of: row, matching: DeskLabels.text(model.display(file)));
      expect(t.getCenter(icon).dy, closeTo(center.dy, .51));
      expect(t.getCenter(name).dy, closeTo(center.dy, .51));
      expect(t.getTopLeft(name).dx, greaterThan(t.getTopRight(icon).dx));
    });
  }
}
