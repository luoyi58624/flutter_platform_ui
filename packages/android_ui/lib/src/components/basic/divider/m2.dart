part of 'index.dart';

extension on AndroidDivider {
  Widget _buildM2(BuildContext context) => Divider(
    vertical: vertical,
    size: size,
    thickness: thickness,
    indent: indent,
    gap: gap,
    color:
        color ??
        Div.of(context).getStyle(Tokens.divider)?.bgColor ??
        Div.of(context).currentColor.withValues(alpha: .12),
    style: style,
    child: child,
  );
}
