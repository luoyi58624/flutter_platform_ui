part of 'watermark.dart';

const _defaultFontSize = 16.0;
const _defaultFontWeight = FontWeight.normal;
const _defaultColor = Color(0x26000000);

extension _WatermarkStyle on Watermark {
  Style get _textStyle => .new(fontSize: fontSize, fontWeight: fontWeight, fontFamily: fontFamily, color: color);
}
