part of 'pager.dart';

/// 按需构建的翻页视图。放在宽高有界的区域，支持手势、翻页按钮和键盘。
///
/// [selectedIndex] 从零开始，由调用方保存，可与 [WinPipsPager] 共用。[onChanged] 为 null
/// 时禁用翻页，不禁用页内控件。拖动只在吸附完成后提交，程序跳页不回调中间经过的索引。
class const WinFlipView({
  super.key,
  required final int itemCount,
  required final int selectedIndex,
  required final IndexedWidgetBuilder itemBuilder,
  required final ValueChanged<int>? onChanged,
  final Axis orientation = .horizontal,
  final bool showButtons = true,
  final FocusNode? focusNode,
  final bool autofocus = false,
}) extends StatefulWidget {
  this : assert(itemCount >= 0), assert(selectedIndex == 0 || selectedIndex > 0 && selectedIndex < itemCount);

  @override
  State<WinFlipView> createState() => _FlipState();
}

class _FlipState extends State<WinFlipView> {
  late final _controller = PageController(initialPage: widget.selectedIndex, keepPage: false);
  bool _pending = false;
  int _revision = 0;
  bool _programmatic = false;

  @override
  void didUpdateWidget(WinFlipView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.itemCount != widget.itemCount ||
        oldWidget.orientation != widget.orientation ||
        oldWidget.onChanged != null && widget.onChanged == null) {
      _align();
    }
  }

  @override
  void dispose() {
    _revision++;
    _controller.dispose();
    super.dispose();
  }

  /// 先等视口接收新的页数与方向，再对齐外部选择。大跨度跳转不挂载中间页。
  /// 手势打断或另一条命令到来后，旧动画完成不能把新命令误认为一次用户滑动。
  void _align() {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _pending = false;
      if (!mounted || widget.itemCount == 0 || !_controller.hasClients) return;
      final target = widget.selectedIndex;
      final gap = ((_controller.page ?? 0) - target).abs();
      if (gap < .000001 && !_controller.position.isScrollingNotifier.value) return;
      final token = ++_revision;
      _programmatic = true;
      try {
        if (gap > 1 || gap < .000001 || MediaQuery.disableAnimationsOf(context)) {
          _controller.jumpToPage(target);
        } else {
          await _controller.animateToPage(target, duration: const .new(milliseconds: 180), curve: Curves.easeOutCubic);
        }
      } finally {
        if (_revision == token) _programmatic = false;
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _scroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics is! PageMetrics) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _revision++;
      _programmatic = false;
    }
    if (n is ScrollEndNotification && !_pending && !_programmatic && widget.itemCount > 0) {
      final page = (n.metrics as PageMetrics).page?.round();
      if (page != null && page >= 0 && page < widget.itemCount && page != widget.selectedIndex) {
        widget.onChanged?.call(page);
        _align();
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) return const SizedBox.shrink();
    final s = ControlSkin.of(context);
    final axis = widget.orientation;
    final rtl = Directionality.of(context) == .rtl;
    final index = widget.selectedIndex;
    final change = widget.onChanged;
    final enabled = change != null && widget.itemCount > 1;
    final page = NotificationListener<ScrollNotification>(
      onNotification: _scroll,
      child: PageView.builder(
        scrollDirection: axis,
        controller: _controller,
        physics: enabled ? null : const NeverScrollableScrollPhysics(),
        itemCount: widget.itemCount,
        itemBuilder: widget.itemBuilder,
      ),
    );
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: enabled,
      onKeyEvent: (node, e) => _PageKeys.handle(node, e, axis, rtl, index, widget.itemCount, 1, change),
      child: Builder(
        builder: (context) {
          final focus = Focus.of(context);
          Widget arrow(bool next) {
            final symbol = _PageKeys.symbol(axis, rtl, next);
            final vertical = axis == .vertical;
            final ink = s.contrast ? s.ink : const Color(0xffffffff);
            return Positioned(
              top: symbol == .up ? 0 : null,
              bottom: symbol == .down ? 0 : null,
              left: symbol == .left ? 0 : null,
              right: symbol == .right ? 0 : null,
              child: ExcludeFocus(
                child: WinCommandButton(
                  semanticLabel: next ? '下一页' : '上一页',
                  width: vertical ? 48 : 32,
                  height: vertical ? 32 : 48,
                  style: .new(
                    bgColor: s.contrast ? s.paper : const .new(0x79000000),
                    onHover: .new(bgColor: s.contrast ? s.hotFill : const .new(0xb9000000)),
                    onTap: .new(bgColor: s.contrast ? s.downFill : const .new(0xe0000000)),
                  ),
                  onPressed: () {
                    FocusUtil.requestFocus(focus, reason: .pointer);
                    change!(index + (next ? 1 : -1));
                  },
                  child: WinIcon(symbol, color: ink),
                ),
              ),
            );
          }

          return Div(
            semantics: .new(container: true, value: '第 ${index + 1} 页，共 ${widget.itemCount} 页'),
            style: focus.hasPrimaryFocus ? s.innerFocus : null,
            child: Stack(
              fit: .expand,
              alignment: .center,
              children: [
                page,
                if (enabled && widget.showButtons && index > 0) arrow(false),
                if (enabled && widget.showButtons && index < widget.itemCount - 1) arrow(true),
              ],
            ),
          );
        },
      ),
    );
  }
}
