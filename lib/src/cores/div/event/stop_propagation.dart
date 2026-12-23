import '../../../official_widgets.dart';
import '../div.dart' show Div;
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
}
