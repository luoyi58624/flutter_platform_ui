import 'package:core_widgets/cores.dart';

/// Material 2 悬浮滚动条，与宿主共享控制器，不占用正文尺寸。
class M2Scrollbar extends Scrollbar {
  const M2Scrollbar();

  @override
  Widget build(BuildContext context, Widget child, ScrollableDetails details) {
    final axis = axisDirectionToAxis(details.direction);
    return RawScrollbar(
      controller: details.controller,
      thumbColor: ThemeModeProvider.isDark(context) ? const Color(0x80ffffff) : const Color(0x66000000),
      radius: const Radius.circular(4),
      thickness: 6,
      // 双轴视口的两个方向具有相同的通知深度。
      notificationPredicate: (notification) => notification.depth == 0 && notification.metrics.axis == axis,
      child: child,
    );
  }
}
