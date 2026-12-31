part of 'index.dart';

extension on _StyleTransitionPageState {
  /// Element Dialog：入场向下淡入，关闭时面板和遮罩从当前进度倒放。
  Future<void> _showElementDialog() {
    const Duration duration = .new(milliseconds: 250);
    const Style panel = .new(
      opacity: 1,
      transform: .translateY(0),
      starting: .new(opacity: 0, transform: .translateY(-24)),
      transition: [.field(.opacity, duration, Curves.linear), .field(.transform, duration, Curves.easeOut)],
    );
    const Style scrim = .new(
      bgColor: .new(0x8a000000),
      starting: .new(bgColor: .new(0x00000000)),
      transition: [.field(.bgColor, duration, Curves.decelerate)],
    );

    var visible = true;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '关闭弹窗',
      barrierColor: const .new(0x00000000),
      transitionDuration: .zero,
      transitionBuilder: (_, _, _, child) => child,
      pageBuilder: (_, _, _) => StatefulBuilder(
        builder: (context, setState) {
          void close() => setState(() => visible = false);

          final dialog = Transition(
            key: const .new('floating-panel'),
            show: visible,
            enter: panel,
            reverse: true,
            child: _ElementDialogContent(close),
          );

          // 点遮罩、按返回键和点按钮一样，先倒放，结束后才关闭路由。
          return PopScope<void>(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) close();
            },
            child: Transition(
              show: visible,
              enter: scrim,
              reverse: true,
              event: const .new(behavior: .deferToChild),
              onAfterLeave: () {
                if (ModalRoute.isCurrentOf(context) == true) Navigator.of(context).pop();
              },
              child: SafeArea(
                minimum: const .all(20),
                child: Center(child: dialog),
              ),
            ),
          );
        },
      ),
    );
  }
}
