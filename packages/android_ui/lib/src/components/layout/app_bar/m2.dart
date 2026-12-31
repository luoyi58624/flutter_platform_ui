part of 'index.dart';

extension on AndroidAppBar {
  Color _m2Fill(StyleContext vars) => vars.isDark ? vars.cardColor : vars.primary;

  Style _m2Bar(double elevation) => Style(
    height: 56,
    iconSize: 24,
    fontSize: 20,
    fontWeight: .w500,
    boxShadow: elevation == 0 ? null : AndroidShadow.scale(AndroidShadow.appBar, elevation / 4),
  );
}
