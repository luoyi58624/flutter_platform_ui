part of 'index.dart';

/// 两个弹窗共用官方路由和内容布局。默认使用普通弹窗的原地淡出效果。
abstract final class _DialogDemo {
  /// 关闭路由自带的过渡，按钮、遮罩和系统返回都先请求面板离场。
  static Future<void> show(
    BuildContext context, {
    String title = '弹窗已就位',
    String hint = '打开时从上方滑入。点下方按钮或弹窗外的遮罩，观察它在原地淡出。',
    Color scrim = const .new(0x6617253d),
    Style enter = _FloatingPanel.defaultEnter,
    Style Function(ResolvedBox) exit = _FloatingPanel.defaultExit,
  }) => showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭弹窗',
    barrierColor: const .new(0x00000000),
    transitionDuration: .zero,
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (context, _, _) => _FloatingPanel(
      scrim: scrim,
      enter: enter,
      exit: exit,
      onHidden: () {
        if (ModalRoute.isCurrentOf(context) == true) Navigator.of(context).pop();
      },
      builder: (close) => PopScope<void>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) close();
        },
        child: Div(
          style: const .new(
            width: 360,
            padding: .all(24),
            bgColor: .new(0xffffffff),
            color: .new(0xff17253d),
            borderRadius: .all(.circular(18)),
          ),
          child: Scroll.single(
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 16,
              children: [
                Div(style: _Styles.heading, child: title),
                Div(style: _Styles.hint, child: hint),
                Button(style: _Styles.primary, onTap: (_) => close(), child: '关闭弹窗'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
