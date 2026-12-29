import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 用弹窗、浮层和消息演示 [Style.starting] 入场、交互状态过渡与离场。
class StartingPage extends StatefulWidget {
  const StartingPage({super.key});

  @override
  State<StartingPage> createState() => _StartingPageState();
}

class _StartingPageState extends State<StartingPage> {
  static const _messages = ['小满发来一张照片', '阿宁发来一条语音', '小北分享了一份文档'];
  int _messageId = 0;
  bool _read = false;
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

  /// 关闭官方路由自带的过渡。按钮、遮罩和系统返回都先请求面板淡出。
  Future<void> _showDialog() => showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭弹窗',
    barrierColor: const .new(0x00000000),
    transitionDuration: .zero,
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (context, _, _) => _FloatingPanel(
      modal: true,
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
                const Div(style: _heading, child: '弹窗已就位'),
                const Div(style: _hint, child: '打开时从上方滑入。点下方按钮或弹窗外的遮罩，观察它在原地淡出。'),
                Button(style: _primary, onTap: (_) => close(), child: '关闭弹窗'),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// 两组使用相同的目标样式和过渡，唯一区别是新节点有没有入场起点。
  Widget _preview({required bool withStarting}) => Column(
    crossAxisAlignment: .stretch,
    spacing: 8,
    children: [
      Div(
        style: const .new(fontSize: 14, fontWeight: .w600),
        child: withStarting ? 'transition + starting' : '仅 transition',
      ),
      Div(
        // 新消息换 key，创建新的 Div；切换已读状态保留 key，不会重播入场。
        key: ValueKey(_messageId),
        style: .new(
          opacity: 1,
          transform: const .translateY(0),
          // starting 只为 transition 覆盖的属性提供入场起点。
          starting: withStarting ? const .new(opacity: 0, transform: .translateY(20)) : null,
          transition: const [
            .fields({.opacity, .transform}, .new(milliseconds: 500), Curves.easeOut),
            .field(.bgColor, .new(milliseconds: 280)),
          ],
          bgColor: _read ? const .new(0xfff1f3f7) : const .new(0xffe2edff),
          padding: const .all(18),
          borderRadius: .circular(14),
        ),
        child: Row(
          spacing: 12,
          children: [
            const Icon.svg(
              '<svg viewBox="0 0 24 24"><path d="M4 4h16v13H9l-5 4V4Z M8 9h8 M8 13h5" '
              'fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"/></svg>',
              size: 22,
              color: .new(0xff2861dd),
            ),
            Expanded(child: Div(child: _messages[_messageId % _messages.length])),
            Div(
              style: .new(fontSize: 13, color: _read ? const .new(0xff59677e) : const .new(0xff2154bb)),
              child: _read ? '已读' : '未读',
            ),
          ],
        ),
      ),
    ],
  );

  static const Style _heading = .new(fontSize: 20, fontWeight: .w700);
  static const Style _hint = .new(fontSize: 14, lineHeight: 1.6, color: .new(0xff53647e));
  static const Style _button = .new(
    padding: .symmetric(horizontal: 18, vertical: 12),
    borderRadius: .all(.circular(10)),
    cursor: SystemMouseCursors.click,
    fontSize: 15,
    fontWeight: .w600,
    transition: [
      .fields({.opacity, .transform}, .new(milliseconds: 150)),
    ],
    onHover: .new(opacity: .88, transform: .translateY(-2)),
    onTap: .new(opacity: .72, transform: .scale(.96)),
    onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
    onFocusVisible: .new(outline: .new(outlineColor: .new(0xff2861dd), outlineWidth: 2, outlineOffset: 2)),
  );
  static final _primary = _button.merge(const .new(bgColor: .new(0xff2861dd), color: .new(0xffffffff)));
  static final _secondary = _button.merge(const .new(bgColor: .new(0xffedf3ff), color: .new(0xff2154bb)));

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: 'Style 过渡',
    child: Center(
      child: SizedBox(
        width: 560,
        child: Scroll.single(
          padding: const .all(24),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              const Div(style: _heading, child: '弹窗与浮层'),
              const Div(style: _hint, child: '两者都从上方淡入，关闭时原地淡出。色块直接插入 Overlay，点击色块即可移除。'),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  Button(style: _primary, disabled: _block != null, onTap: (_) => _showDialog(), child: '打开弹窗'),
                  Button(style: _secondary, disabled: _block != null, onTap: (_) => _insertBlock(), child: '插入色块'),
                ],
              ),
              const Div(style: .new(height: 1, bgColor: .new(0xffe2e7ef))),
              const Div(style: _heading, child: '新消息提醒'),
              const Div(
                style: _hint,
                child: '新通知没有旧样式，只有 transition 时会直接出现。加上 starting，就能从下方 20 像素处淡入。标为已读时，底色渐变，通知不会重新入场。',
              ),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  Button(
                    style: _primary,
                    onTap: (_) => setState(() {
                      _messageId++;
                      _read = false;
                    }),
                    child: '接收新消息',
                  ),
                  Button(
                    style: _secondary,
                    onTap: (_) => setState(() => _read = !_read),
                    child: _read ? '标为未读' : '标为已读',
                  ),
                ],
              ),
              _preview(withStarting: false),
              _preview(withStarting: true),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 两种宿主共用同一套 Div 过渡，只有淡出完成后的移除方式不同。
class _FloatingPanel extends StatefulWidget {
  const _FloatingPanel({required this.builder, required this.onHidden, this.modal = false});

  final Widget Function(VoidCallback close) builder;
  final VoidCallback onHidden;
  final bool modal;

  @override
  State<_FloatingPanel> createState() => _FloatingPanelState();
}

class _FloatingPanelState extends State<_FloatingPanel> {
  // 面板用 opacity 和 transform，遮罩用 bgColor。共用过渡声明，让两者同进同退。
  static const Style _enter = .new(
    opacity: 1,
    transform: .translateY(0),
    starting: .new(opacity: 0, transform: .translateY(-36)),
    transition: [
      .fields({.opacity, .transform, .bgColor}, .new(milliseconds: 400), Curves.easeOutCubic),
    ],
  );
  Style? _exit;

  /// 即使入场中途关闭，也停在当前高度，只让透明度过渡到 0。
  void _close(DivElement panel) {
    if (_exit != null) return;
    setState(() {
      _exit = .new(
        opacity: 0,
        transform: panel.currentStyle.box.transform,
        transition: const [
          .fields({.opacity, .bgColor}, .new(milliseconds: 240), Curves.easeInOut),
        ],
      );
    });

    // 监听真实样式帧，不用定时器猜测移除时机。首帧就关闭时可能已经透明。
    void finishIfHidden() {
      if (panel.currentStyle.box.opacity != 0) return;
      panel.styleChanges.removeListener(finishIfHidden);
      widget.onHidden();
    }

    panel.styleChanges.addListener(finishIfHidden);
    finishIfHidden();
  }

  @override
  Widget build(BuildContext context) {
    final motion = _exit ?? _enter;
    final panel = SafeArea(
      minimum: const .all(20),
      child: Center(
        child: Div(
          key: const .new('floating-panel'),
          disabled: _exit != null,
          style: motion,
          child: Builder(builder: (context) => widget.builder(() => _close(context.div.element))),
        ),
      ),
    );
    if (!widget.modal) return panel;

    // 只绘制遮罩渐变，空白处的点击仍由 Flutter 的 ModalBarrier 处理。
    const clear = Color(0x0017253d);
    return Div(
      event: const .new(behavior: .deferToChild),
      style: .new(
        bgColor: _exit == null ? const .new(0x6617253d) : clear,
        starting: const .new(bgColor: clear),
        transition: motion.transition,
      ),
      child: panel,
    );
  }
}
