import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import 'catalog.dart';
import 'session.dart';

/// 来自任务栏的拖动只重排；来自应用列表或开始磁贴才表示新增固定。
typedef AppLink = ({DeskApp app, bool fromTaskbar});

/// 在三个入口之间共用鼠标拖放。触摸拖动仍然滚动列表，长按和右键保留给上下文菜单。
class const AppDrag({
  super.key,
  required final DeskApp app,
  required final Widget child,
  final bool fromTaskbar = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final session = DesktopSession.of(context);
    return WinDraggable<AppLink>(
      dragAnchorStrategy: (_, _, _) => const Offset(28, 28),
      data: (app: app, fromTaskbar: fromTaskbar),
      onDragStarted: () {
        session.retainPreview();
        session.preview.value = null;
        session.draggingApp.value = app;
      },
      onDragCompleted: session.finishAppDrag,
      onDraggableCanceled: (_, _) => session.finishAppDrag(),
      feedback: ValueListenableBuilder(
        valueListenable: session.draggingApp,
        builder: (context, active, child) => active == app ? child! : const SizedBox.shrink(),
        child: SizedBox.square(
          dimension: 56,
          child: WinFlyoutSurface(
            translucent: false,
            color: session.prefs.accent,
            child: Center(child: app.icon(32)),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: .25, child: child),
      child: Opacity(opacity: 1, child: child),
    );
  }
}
