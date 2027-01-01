import 'package:core_widgets/cores.dart' show ThemeModeProvider;
import 'package:core_widgets/flutter_widgets.dart';

/// Flutter Scrollable 的细型悬浮滚动条。长按滑块可加宽并拖动定位。
/// core_widgets 的 Scroll 已有同名滚动条配置，使用它时无需再包一层。
class IosScrollbar extends RawScrollbar {
  /// 常显或交互拖动时应为滚动视图和滚动条传入同一个 controller。
  const IosScrollbar({super.key, required super.child, super.controller, super.thumbVisibility})
    : super(
        interactive: true,
        thickness: 3,
        radius: const .circular(4),
        mainAxisMargin: 3,
        crossAxisMargin: 3,
        minThumbLength: 36,
        minOverscrollLength: 8,
        pressDuration: const .new(milliseconds: 320),
        timeToFade: const .new(milliseconds: 1200),
        fadeDuration: const .new(milliseconds: 220),
      );

  @override
  RawScrollbarState<IosScrollbar> createState() => _ScrollbarState();
}

class _ScrollbarState extends RawScrollbarState<IosScrollbar> {
  late final _press = AnimationController(vsync: this, duration: const .new(milliseconds: 120))..addListener(_resize);

  void _resize() {
    scrollbarPainter.updateThickness(3 + 5 * _press.value, widget.radius!);
  }

  @override
  void updateScrollbarPainter() {
    super.updateScrollbarPainter();
    scrollbarPainter.color = .new(ThemeModeProvider.isDark(context) ? 0x88ffffff : 0x77000000);
    _resize();
  }

  @override
  void handleThumbPressStart(Offset localPosition) {
    super.handleThumbPressStart(localPosition);
    _press.forward();
  }

  @override
  void handleThumbPressEnd(Offset localPosition, Velocity velocity) {
    super.handleThumbPressEnd(localPosition, velocity);
    _press.reverse();
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }
}
