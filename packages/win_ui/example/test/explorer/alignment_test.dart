import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);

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
        final label = find.descendant(of: row, matching: find.text(model.display(item)));
        final path = find.descendant(of: row, matching: find.text(item.parent!.path));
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
      final name = find.descendant(of: row, matching: find.text(model.display(file)));
      expect(t.getCenter(icon).dy, closeTo(center.dy, .51));
      expect(t.getCenter(name).dy, closeTo(center.dy, .51));
      expect(t.getTopLeft(name).dx, greaterThan(t.getTopRight(icon).dx));
    });
  }
}
