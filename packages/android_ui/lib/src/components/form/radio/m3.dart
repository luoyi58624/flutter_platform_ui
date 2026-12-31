part of 'index.dart';

extension<T> on AndroidRadioState<T> {
  /// 内圆直径为外环的一半，不依赖图标字体的留白。
  Widget _m3Ring(StyleContext vars, bool checked, double size) {
    final ink = widget.disabled
        ? vars.textColor.withValues(alpha: .38)
        : checked
        ? vars.primary
        : vars.iconColor;
    return Div(
      style: .new(
        width: size,
        height: size,
        alignment: .center,
        borderRadius: .circular(size / 2),
        border: .all(borderColor: ink, borderWidth: 2, align: .inside),
      ),
      child: Div(
        style: .new(
          width: size / 2,
          height: size / 2,
          borderRadius: .circular(size / 4),
          bgColor: ink,
          transform: .scale(checked ? 1 : 0),
          transition: const [.all(.new(milliseconds: 150), Curves.easeOut)],
        ),
      ),
    );
  }
}
