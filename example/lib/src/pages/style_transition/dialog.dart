part of 'index.dart';

extension on _StyleTransitionPageState {
  /// 普通弹窗从上方滑入，关闭时停在当前位置淡出。
  Future<void> _showDialog() {
    const Color scrim = .new(0x6617253d);
    final clear = scrim.withValues(alpha: 0);
    Style? leave;

    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '关闭弹窗',
      barrierColor: const .new(0x00000000),
      transitionDuration: .zero,
      transitionBuilder: (_, _, _, child) => child,
      pageBuilder: (_, _, _) => StatefulBuilder(
        builder: (context, setState) {
          final visible = leave == null;
          final panel = Transition(
            key: const .new('floating-panel'),
            show: visible,
            enter: _Styles.slideIn,
            leave: leave,
            child: Builder(
              builder: (context) {
                void close() {
                  if (leave == null) setState(() => leave = _Styles.fadeOut(context));
                }

                return PopScope<void>(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) close();
                  },
                  child: _defaultContent(close),
                );
              },
            ),
          );

          // 遮罩只负责绘制，空白处的点击仍由 Flutter 的 ModalBarrier 处理。
          return Transition(
            show: visible,
            event: const .new(behavior: .deferToChild),
            enter: .new(
              bgColor: scrim,
              starting: .new(bgColor: clear),
              transition: _Styles.slideIn.transition,
            ),
            leave: leave == null ? null : .new(bgColor: clear, transition: leave!.transition),
            onAfterLeave: () {
              if (ModalRoute.isCurrentOf(context) == true) Navigator.of(context).pop();
            },
            child: SafeArea(
              minimum: const .all(20),
              child: Center(child: panel),
            ),
          );
        },
      ),
    );
  }

  static Widget _defaultContent(VoidCallback close) => Div(
    style: const .new(
      width: 360,
      padding: .all(24),
      bgColor: .new(0xffffffff),
      color: .new(0xff17253d),
      borderRadius: .all(.circular(18)),
    ),
    child: Scroll(
      children: [
        Column(
          crossAxisAlignment: .stretch,
          spacing: 16,
          children: [
            const Div(style: _Styles.heading, child: '弹窗已就位'),
            const Div(style: _Styles.hint, child: '打开时从上方滑入。点下方按钮或弹窗外的遮罩，观察它在原地淡出。'),
            Button(style: _Styles.primary, onTap: (_) => close(), child: '关闭弹窗'),
          ],
        ),
      ],
    ),
  );
}
