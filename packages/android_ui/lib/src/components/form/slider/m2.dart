part of 'index.dart';

extension on _SliderThumb {
  /// M2 数值气泡单独配色，M3 直接使用普通工具提示的反色表面。
  Style _m2Tooltip(StyleContext theme) {
    final ink = theme.isDark ? theme.white : theme.black;
    final base = theme.isDark ? theme.bgColor : theme.white;
    return Style(
      minWidth: 32,
      padding: .symmetric(horizontal: 12),
      bgColor: .alphaBlend(ink.withAlpha(153), base.withAlpha(229)),
      fontWeight: .w400,
      letterSpacing: .25,
    );
  }

  Widget _m2Handle(bool pressed) => Stack(
    alignment: .center,
    clipBehavior: .none,
    children: [
      Positioned(
        width: 50,
        height: 50,
        child: Div(
          style: .new(
            borderRadius: .circular(25),
            bgColor: active.withValues(alpha: .14),
            opacity: pressed ? 1 : 0,
            transform: .scale(pressed ? 1 : .4),
            transition: [.all(.new(milliseconds: 150), Curves.ease)],
          ),
        ),
      ),
      Positioned.fill(
        child: Div(
          style: .new(
            bgColor: active,
            borderRadius: .circular(state.theme.thumbSize!.shortestSide / 2),
            boxShadow: AndroidShadow.thumb,
            outline: state.isThumbFocused(index)
                ? Outline(outlineColor: active, outlineWidth: 2, outlineOffset: 2)
                : null,
          ),
        ),
      ),
    ],
  );
}
