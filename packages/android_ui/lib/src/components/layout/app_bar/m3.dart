part of 'index.dart';

extension on AndroidAppBar {
  Style _m3Bar(double elevation) => Style(iconSize: 24, boxShadow: AndroidShadow.elevation(elevation));

  /// 正文滑入下方时只提升色阶，不用 M2 的强投影覆盖首行。
  Style? _m3Under(StyleContext vars, double elevation, Style? custom) {
    if (elevation == 0 || custom?.bgColor != null || custom?.gradient != null) return null;
    final bg = vars.surfaceContainer;
    return Style(
      bgColor: bg,
      vars: {
        Tokens.currentBgColor: bg,
        Tokens.iconButton: AndroidIconButtonThemeData(style: .new(vars: {Tokens.currentBgColor: bg})),
      },
    );
  }
}
