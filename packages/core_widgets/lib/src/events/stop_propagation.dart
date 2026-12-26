import '../../flutter_widgets.dart';
import '../cores/div/div.dart' show Div;
import 'dispatcher.dart' show EventDispatcher;
import 'event.dart' show Event, EventDetails;

/// 在 onTapDown 中阻止子树的主键点击向外冒泡，保留拖拽、悬停与键盘事件。
///
/// 例如在可点击的卡片中包裹收藏按钮，点击按钮时不触发整卡操作。
class StopPropagation extends Div {
  const StopPropagation({super.key, required Widget child})
    : super(
        event: const Event(behavior: HitTestBehavior.deferToChild, onTapDown: _stop),
        child: child,
      );

  static void _stop(EventDetails event) => event.stopPropagation();

  /// 原生控件接管按下事件时，阻止外层 Div 登记手势并保留焦点。
  /// 此次按下已被其他控件拦截时返回 false。
  static bool pointerDown(PointerDownEvent event) => EventDispatcher.stopPointerDownPropagation(event);
}
