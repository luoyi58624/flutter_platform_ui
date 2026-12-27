import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  testWidgets('所有文件与工具栏图形在列表、平铺与大图标三档都实际绘制，格外保持透明', (t) async {
    for (final side in [16, 46, 112]) {
      const columns = 5;
      final count = WinStockSymbol.values.length;
      final cell = side + 6;
      final picture = ui.PictureRecorder();
      final canvas = Canvas(picture);
      final seen = <Object>{};
      for (final item in WinStockSymbol.values) {
        await t.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: WinStockIcon(item, size: side.toDouble(), semanticLabel: item.name),
            ),
          ),
        );
        expect(find.bySemanticsLabel(item.name), findsOne);
        final icon = find.descendant(of: find.byType(WinStockIcon), matching: find.byType(CustomPaint));
        expect(t.getSize(icon), Size.square(side.toDouble()));
        final painter = t.widget<CustomPaint>(icon).painter!;
        final point = Offset((item.index % columns) * cell + 3.0, (item.index ~/ columns) * cell + 3.0);
        canvas.save();
        canvas.translate(point.dx, point.dy);
        painter.paint(canvas, t.getSize(icon));
        canvas.restore();
      }
      final recording = picture.endRecording();
      final width = cell * columns;
      final image = recording.toImageSync(width, ((count + columns - 1) ~/ columns) * cell);
      final data = await t.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba));
      image.dispose();
      recording.dispose();
      final pixels = data!.buffer.asUint32List();
      for (final item in WinStockSymbol.values) {
        var visible = 0;
        final colors = <int>[];
        for (var y = 0; y < cell; y++) {
          final offset = (item.index ~/ columns * cell + y) * width + (item.index % columns) * cell;
          for (var x = 0; x < cell; x++) {
            final pixel = pixels[offset + x];
            if (pixel == 0) continue;
            if (x < 2 || y < 2 || x >= cell - 2 || y >= cell - 2) fail('$item @ $side 越界: $x, $y');
            visible++;
            colors.add(pixel);
          }
        }
        expect(visible, greaterThan(side * side * .05), reason: '$item @ $side 不应空白');
        expect(seen.add(Object.hashAll(colors)), true, reason: '$item @ $side 不应复用错误图形');
      }
    }
  });
}
