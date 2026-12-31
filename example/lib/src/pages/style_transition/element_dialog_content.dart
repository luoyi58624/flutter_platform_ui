part of 'index.dart';

/// 旧版 el.dialog.alert 的确认面板。两个按钮只请求关闭，由外层完成退场。
class _ElementDialogContent extends StatelessWidget {
  const _ElementDialogContent(this.close);

  final VoidCallback close;

  static const Style _cancel = .new(
    minWidth: 72,
    minHeight: 40,
    padding: .symmetric(horizontal: 12),
    borderRadius: .all(.circular(4)),
    boxShadow: [.new(color: .new(0x33000000), blurRadius: 4, offset: .new(0, 2))],
    cursor: SystemMouseCursors.click,
    fontWeight: .w500,
    letterSpacing: 4,
    color: .new(0xff404040),
    bgColor: .new(0xfff2f2f2),
    onHover: .new(bgColor: .new(0xffe8e8e8)),
    onTap: .new(bgColor: .new(0xffdedede)),
    onFocusVisible: .new(outline: .new(outlineColor: .new(0xff00796b), outlineWidth: 2, outlineOffset: 2)),
  );
  static final _confirm = _cancel.merge(
    const .new(
      color: .new(0xffededed),
      bgColor: .new(0xff009688),
      onHover: .new(bgColor: .new(0xff00897b)),
      onTap: .new(bgColor: .new(0xff00796b)),
    ),
  );

  @override
  Widget build(BuildContext context) => Div(
    style: const .new(
      width: 450,
      padding: .all(16),
      bgColor: .new(0xffffffff),
      borderRadius: .all(.circular(6)),
      boxShadow: [
        .new(color: .new(0x29000000), blurRadius: 1.6),
        .new(color: .new(0x1f000000), blurRadius: 3),
        .new(color: .new(0x14000000), blurRadius: 6),
      ],
      color: .new(0xff242424),
      fontSize: 15,
      lineHeight: 1.4,
    ),
    child: Scroll(
      children: [
        Column(
          crossAxisAlignment: .stretch,
          spacing: 16,
          children: [
            const Div(style: _Styles.heading, child: '提示'),
            const Div(child: '你确定要关闭吗？'),
            Wrap(
              alignment: .end,
              spacing: 8,
              runSpacing: 8,
              children: [
                Button(style: _cancel, onTap: (_) => close(), child: '取消'),
                Button(style: _confirm, onTap: (_) => close(), child: '确定'),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}
