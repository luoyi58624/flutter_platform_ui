part of 'index.dart';

extension<T> on AndroidRadioState<T> {
  /// 不依赖图标字体的留白，20 的外环和 10 的实心圆按 size 同比缩放。
  Widget _m3Ring(StyleContext vars, bool checked) {
    final ink = disabled
        ? vars.textColor.withValues(alpha: .38)
        : checked
        ? vars.primary
        : vars.iconColor;
    return Div(
      style: .new(
        width: _size,
        height: _size,
        alignment: .center,
        borderRadius: .circular(_size / 2),
        border: .all(borderColor: ink, borderWidth: _size / 10, align: .inside),
      ),
      child: Div(
        style: .new(
          width: _size / 2,
          height: _size / 2,
          borderRadius: .circular(_size / 4),
          bgColor: ink,
          transform: .scale(checked ? 1 : 0),
          transition: const [.all(.new(milliseconds: 150), Curves.easeOut)],
        ),
      ),
    );
  }
}
