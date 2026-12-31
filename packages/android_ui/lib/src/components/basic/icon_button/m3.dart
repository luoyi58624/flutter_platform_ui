part of 'index.dart';

extension on AndroidIconButtonState {
  /// 焦点框与悬停区同大，在顶栏拉高外层点击区域时仍然居中。
  Widget _m3Face(BuildContext context, Color? ink, Widget icon) {
    final state = Div.of(context);
    final focused = !disabled && state.hasFocusVisible;
    final size = state.removeHitPadding ? null : themeData.hoverRadius! * 2;
    return Div(
      style: .new(
        width: size,
        height: size,
        widthFactor: 1,
        heightFactor: 1,
        alignment: .center,
        borderRadius: style.borderRadius,
        outline: focused ? .new(outlineWidth: 2, outlineColor: ink ?? state.primary) : null,
      ),
      child: icon,
    );
  }
}
