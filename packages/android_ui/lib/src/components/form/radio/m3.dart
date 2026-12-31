part of 'index.dart';

extension<T> on AndroidRadioState<T> {
  /// 外环直径 20，圆点直径 10，不依赖图标字体的留白。
  Widget _m3Ring(StyleContext vars, bool checked) {
    final ink = widget.disabled
        ? vars.textColor.withValues(alpha: .38)
        : checked
        ? vars.primary
        : vars.iconColor;
    return Div(
      style: .new(
        width: 20,
        height: 20,
        alignment: .center,
        borderRadius: .circular(10),
        border: .all(borderColor: ink, borderWidth: 2, align: .inside),
      ),
      child: Div(
        style: .new(
          width: 10,
          height: 10,
          borderRadius: .circular(5),
          bgColor: ink,
          transform: .scale(checked ? 1 : 0),
          transition: const [.all(.new(milliseconds: 150), Curves.easeOut)],
        ),
      ),
    );
  }
}
