part of 'index.dart';

/// 比较路由弹窗与无模态遮罩的 OverlayEntry。
class _FloatingExamples extends StatefulWidget {
  const _FloatingExamples();

  @override
  State<_FloatingExamples> createState() => _FloatingExamplesState();
}

class _FloatingExamplesState extends State<_FloatingExamples> {
  OverlayEntry? _block;

  @override
  void dispose() {
    _removeBlock();
    super.dispose();
  }

  /// 直接插入 Flutter Overlay，不加遮罩。再次点击插入按钮不会叠放多个色块。
  void _insertBlock() {
    if (_block != null) return;
    final entry = OverlayEntry(
      builder: (_) => _FloatingPanel(
        onHidden: () {
          if (mounted) setState(_removeBlock);
        },
        builder: (close) => Button(
          style: const .new(
            width: 220,
            height: 112,
            bgColor: .new(0xff6952c6),
            color: .new(0xffffffff),
            fontSize: 16,
            fontWeight: .w600,
            cursor: SystemMouseCursors.click,
            boxShadow: [.new(color: .new(0x406952c6), blurRadius: 24, offset: .new(0, 10))],
            onFocusVisible: .new(outline: .new(outlineColor: .new(0xff36257a), outlineWidth: 2, outlineOffset: 2)),
          ),
          onTap: (_) => close(),
          child: '点击移除',
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    setState(() => _block = entry);
  }

  /// 正常淡出和页面直接销毁共用清理逻辑。
  void _removeBlock() {
    _block
      ?..remove()
      ..dispose();
    _block = null;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 16,
    children: [
      const Div(style: _Styles.heading, child: '弹窗与浮层'),
      const Div(style: _Styles.hint, child: '普通弹窗原地淡出，Element 弹窗向上淡出。色块直接插入 Overlay，点击色块即可移除。'),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          Button(
            style: _Styles.primary,
            disabled: _block != null,
            onTap: (_) => _DialogDemo.show(context),
            child: '打开弹窗',
          ),
          Button(
            style: _Styles.primary,
            disabled: _block != null,
            onTap: (_) => _ElementDialog.show(context),
            child: 'Element 弹窗',
          ),
          Button(style: _Styles.secondary, disabled: _block != null, onTap: (_) => _insertBlock(), child: '插入色块'),
        ],
      ),
    ],
  );
}
