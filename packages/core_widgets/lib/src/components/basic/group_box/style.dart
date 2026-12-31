part of 'group_box.dart';

const _defaultTitleStyle = Style(fontWeight: .w600, color: .new(0xff344563), padding: .only(bottom: 8));

/// 底线画在正文上方，不增加分组高度，也不裁剪子控件。
class const _GroupDivider(final Color color) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Rect.fromLTWH(0, size.height - 1, size.width, 1), Paint()..color = color);

  @override
  bool shouldRepaint(_GroupDivider oldDelegate) => oldDelegate.color != color;
}
