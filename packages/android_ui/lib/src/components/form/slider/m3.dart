part of 'index.dart';

extension on _SliderThumb {
  /// 端点外盒保持不变，只收窄把手。把手两边各留 4，区间与纵向滑块使用同一套几何。
  Widget _m3Handle(BuildContext context, bool pressed) {
    final vars = Div.of(context);
    final vertical = state.widget.orientation == .vertical;
    final size = state.theme.thumbSize!;
    final focused = state.isThumbFocused(index);
    final thin = size.width * (pressed || focused ? .5 : 1);
    return Center(
      child: Div(
        style: .new(
          width: vertical ? size.height : thin + 8,
          height: vertical ? thin + 8 : size.height,
          alignment: .center,
          bgColor: vars.currentBgColor,
        ),
        child: Div(
          style: .new(
            width: vertical ? size.height : thin,
            height: vertical ? thin : size.height,
            borderRadius: .circular(size.width / 2),
            bgColor: active,
            outline: focused ? .new(outlineColor: active, outlineWidth: 2, outlineOffset: 3) : null,
          ),
        ),
      ),
    );
  }
}
