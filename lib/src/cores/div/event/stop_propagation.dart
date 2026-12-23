import '../../../official_widgets.dart';
import '../view.dart' show ElView;
import 'event.dart' show ElEvent, ElEventDetails;

/// 在 onTapDown 中阻止子树的主键点击向外冒泡，保留拖拽、悬停与键盘事件。
///
/// 例如在可点击的卡片中包裹收藏按钮，点击按钮时不触发整卡操作。
class ElStopPropagation extends ElView {
  const ElStopPropagation({super.key, required Widget child})
    : super(
        event: const ElEvent(behavior: HitTestBehavior.deferToChild, onTapDown: _stop),
        child: child,
      );

  static void _stop(ElEventDetails event) => event.stopPropagation();
}
