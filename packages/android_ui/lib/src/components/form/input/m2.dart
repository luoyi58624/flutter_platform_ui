part of 'index.dart';

extension on _AndroidInputState {
  Widget _slot(BuildContext context, Object? child, IconData? icon, bool start, double slotWidth) {
    final padding = style?.padding?.resolve(Directionality.of(context)) ?? EdgeInsets.zero;
    final rtl = Directionality.of(context) == .rtl;
    final size = icon == null ? 0.0 : math.min(slotWidth, style?.iconSize ?? 24);
    final (:edge, :gap) = InputAppearance.slotInsets(
      slotWidth,
      start != rtl ? padding.left : padding.right,
      icon: size,
    );
    final hasRoom = icon == null || slotWidth >= size + edge + gap + 16;
    final content = Padding(
      padding: EdgeInsetsDirectional.only(
        start: start ? edge : gap,
        end: start ? gap : edge,
        top: input.singleLine ? 0 : padding.top,
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          if (child != null && hasRoom)
            Flexible(
              child: Div(
                style: child is String ? const .new(maxLines: 1, textOverflow: .ellipsis) : null,
                child: child,
              ),
            ),
          if (icon != null) Icon(icon, size: size),
        ],
      ),
    );
    return Div(
      style: .new(maxWidth: slotWidth),
      child: content,
    );
  }
}
