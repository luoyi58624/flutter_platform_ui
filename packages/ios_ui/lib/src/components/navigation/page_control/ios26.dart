part of 'index.dart';

extension on _ControlState {
  /// 翻页进度连续改变圆点宽度和高光位置；高对比度只保留轮廓变化。
  _PageSkin _ios26(StyleContext vars, double light, {required bool glass}) => (
    stretch: 3,
    filter: glass ? glassFilter : null,
    gradient: glass ? GlassSurface.glow(.new(_rtl ? -light : light, 0), dark: vars.isDark) : null,
    shadow: glass ? GlassSurface.reflections : null,
  );
}
