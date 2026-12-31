part of 'index.dart';

extension on AndroidIconButton {
  /// 40 的圆形状态层居中放入 48 的可点击区域。工具栏拉高外层时圆形仍保持原尺寸。
  Widget _m3Face(BuildContext context, Color? ink) {
    final state = Div.of(context);
    final glyph = icon;
    final focused = !disabled && !loading && state.hasFocusVisible;
    return Padding(
      padding: state.removeHitPadding ? .zero : const .all(4),
      child: Div(
        style: .new(
          width: state.removeHitPadding ? null : 40,
          height: state.removeHitPadding ? null : 40,
          widthFactor: 1,
          heightFactor: 1,
          alignment: .center,
          borderRadius: .circular(20),
          outline: focused ? .new(outlineWidth: 2, outlineColor: ink ?? state.primary) : null,
        ),
        child: Div(style: loading ? const .new(opacity: 0) : null, child: glyph is IconData ? Icon(glyph) : glyph),
      ),
    );
  }
}
