import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/painting.dart' as painting show TextPainter;

/// 常见纸张的纵向尺寸，单位为毫米。横向时只交换纸张宽高，页边距按页面方向计。
enum WinPaperSize {
  a3('A3', 297, 420),
  a4('A4', 210, 297),
  a5('A5', 148, 210),
  b5('B5 (JIS)', 182, 257),
  letter('Letter', 215.9, 279.4),
  legal('Legal', 215.9, 355.6);

  const WinPaperSize(this.nameOnPaper, this.width, this.height);
  final String nameOnPaper;
  final double width, height;
}

/// 页面设置的不可变快照。[margins] 的四个分量为毫米而非逻辑像素。
@immutable
class const WinPageSettings({
  final WinPaperSize paper = .a4,
  final bool landscape = false,
  final EdgeInsets margins = const .symmetric(horizontal: 19, vertical: 21),
  final String? source,
}) {
  /// 考虑横纵方向后的纸张尺寸（毫米）。
  Size get millimeters => landscape ? .new(paper.height, paper.width) : .new(paper.width, paper.height);

  /// 纸张内需保留可排版面积，不允许非有限值、负边距或相对两侧的边距重叠。
  bool get valid {
    final size = millimeters;
    return margins.isNonNegative && margins.horizontal < size.width && margins.vertical < size.height;
  }

  @override
  bool operator ==(Object other) =>
      other is WinPageSettings &&
      paper == other.paper &&
      landscape == other.landscape &&
      margins == other.margins &&
      source == other.source;
  @override
  int get hashCode => Object.hash(paper, landscape, margins, source);
}

/// 页面设置的等比例预览。实线为纸张，虚线是可用版心，正文为示意而非排版输出。
/// 给定高度后按约束居中。只绘制缩略图，不读取文件或连接打印机。
class const WinPagePreview({
  super.key,
  required final WinPageSettings settings,
  final double height = 176,
  final String? semanticLabel,
}) extends StatelessWidget {
  this : assert(height > 0 && height < double.infinity);
  @override
  Widget build(BuildContext context) {
    final size = settings.millimeters;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PagePainter(settings, MediaQuery.devicePixelRatioOf(context)),
        child: SizedBox(height: height, width: size.width / size.height * height, child: _description(size)),
      ),
    );
  }

  Widget _description(Size size) => Div(
    semantics: .new(
      image: true,
      label:
          semanticLabel ??
          '${settings.paper.nameOnPaper}，${settings.landscape ? '横向' : '纵向'}，${size.width} × ${size.height} 毫米',
    ),
  );
}

/// 按物理像素画纸边、阴影和虚线。示例文字只排一次，重复使用现有段落。
class _PagePainter extends CustomPainter {
  const _PagePainter(this.value, this.dpi);
  final WinPageSettings value;
  final double dpi;
  static const _sample =
      'Morning by the lake\nA short walk in the park.\nWe followed the path\npast the old bridge.\nThe sky was clear.\nA boat crossed the bay.\nThe water grew still.\nA bird flew away.\nOver the quiet hills\nthe trees turned gold.\n';

  @override
  void paint(Canvas canvas, Size size) {
    final w = (size.width * dpi).round(), h = (size.height * dpi).round();
    if (w < 8 || h < 8) return;
    final sheet = value.millimeters;
    final factor = math.min(w * 5 / 6 / sheet.width, h * 5 / 6 / sheet.height);
    // 理论上的长边为整像素，避免毫米换算的浮点尾差将 170 像素截成 169。
    final width = (sheet.width * factor + 1e-7).floor(), height = (sheet.height * factor + 1e-7).floor();
    if (width < 2 || height < 2) return;
    final x = ((w - width) ~/ 2).toDouble(), y = ((h - height) ~/ 2).toDouble();
    final paper = Rect.fromLTWH(x, y, width.toDouble(), height.toDouble());
    final shade = (math.max(width, height) ~/ 16).toDouble();
    final ink = Paint()..isAntiAlias = false;
    canvas.save();
    canvas.scale(1 / dpi);
    canvas.drawRect(paper.shift(Offset(shade, shade)), ink..color = const .new(0xffa0a0a0));
    canvas.drawRect(paper, ink..color = const .new(0xff000000));
    canvas.drawRect(Rect.fromLTWH(x, y, paper.width - 1, paper.height - 1), ink..color = const .new(0xff808080));
    canvas.drawRect(paper.deflate(1), ink..color = const .new(0xffffffff));
    if (value.valid) {
      final m = value.margins;
      final body = Rect.fromLTRB(
        x + (m.left * factor).round(),
        y + (m.top * factor).round(),
        paper.right - (m.right * factor).round(),
        paper.bottom - (m.bottom * factor).round(),
      ).intersect(paper.deflate(1));
      if (!body.isEmpty) _content(canvas, body, ink);
    }
    canvas.restore();
  }

  void _content(Canvas canvas, Rect rect, Paint ink) {
    ink.color = const .new(0xff808080);
    const dash = 3.0;
    for (var x = rect.left; x < rect.right; x += 2 * dash) {
      final width = math.min(dash, rect.right - x);
      canvas.drawRect(Rect.fromLTWH(x, rect.top, width, 1), ink);
      canvas.drawRect(Rect.fromLTWH(x, rect.bottom - 1, width, 1), ink);
    }
    for (var y = rect.top; y < rect.bottom; y += 2 * dash) {
      final height = math.min(dash, rect.bottom - y);
      canvas.drawRect(Rect.fromLTWH(rect.left, y, 1, height), ink);
      canvas.drawRect(Rect.fromLTWH(rect.right - 1, y, 1, height), ink);
    }
    final content = rect.deflate(3);
    if (content.width < 8 || content.height < 7) return;
    final text = painting.TextPainter(
      text: const TextSpan(
        text: _sample,
        style: .new(fontFamily: 'Arial', fontSize: 7, height: 1.12, color: .new(0xff000000)),
      ),
      textDirection: .ltr,
    )..layout();
    canvas.save();
    canvas.clipRect(content);
    for (var y = content.top; y < content.bottom; y += text.height) {
      text.paint(canvas, Offset(content.left, y));
    }
    canvas.restore();
    text.dispose();
  }

  @override
  bool shouldRepaint(_PagePainter old) => value != old.value || dpi != old.dpi;
}
