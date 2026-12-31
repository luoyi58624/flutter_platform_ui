part of 'index.dart';

/// Material 图标按钮独有的反馈尺寸，波纹可以超出按钮的点击区域。
@ElModelGenerator.copy()
@immutable
class AndroidIconButtonThemeData extends IconButtonThemeData with _$AndroidIconButtonThemeData {
  const AndroidIconButtonThemeData({
    super.size,
    super.iconSize,
    super.rounded,
    super.style,
    this.rippleRadius,
    this.hoverRadius,
  });

  /// 居中波纹完全展开时的半径。
  final double? rippleRadius;

  /// 悬停反馈的半径。
  final double? hoverRadius;
}
