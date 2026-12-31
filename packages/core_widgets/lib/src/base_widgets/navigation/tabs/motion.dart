part of 'tabs.dart';

/// 普通标题切换由本地动画计时；接入 PageView 后直接使用同一帧的分数页码。
extension _TabMotion<T> on TabsState<T> {
  int get _activeIndex {
    final active = effectiveValue;
    return widget.tabs.indexWhere((tab) => tab.value == active);
  }

  Duration get _duration => MediaQuery.maybeDisableAnimationsOf(context) == true ? .zero : widget.animationDuration;

  void _connectPages() {
    final pages = widget.controller;
    if (pages == null) return;
    _indexBeforeAttach = _activeIndex;
    pages.addListener(_readPage);
    // 已挂载的视口不会再发首次布局通知；新视口由 PageDriver 在就绪后通知。
    if (pages.page == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && pages == widget.controller && _indexBeforeAttach != null) _readPage();
    });
  }

  void _selectPage({bool jump = false}) {
    final index = _activeIndex;
    if (index < 0) return;
    final pages = widget.controller;
    final duration = jump ? Duration.zero : _duration;
    if (pages != null && pages.page != null) {
      if (jump) {
        // 重排后按同一个业务值的新下标定位，不经过旧的页面范围。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.controller == pages && _activeIndex == index) pages.jumpToPage(index);
        });
        _position.value = index.toDouble();
      } else {
        _drivingPage = duration != Duration.zero && index != pages.page;
        pages.animateToPage(index, duration: duration, curve: Curves.fastOutSlowIn);
      }
    } else if (duration == Duration.zero || _track.currentContext == null) {
      _position.value = index.toDouble();
    } else {
      _position.animateTo(index.toDouble(), duration: duration, curve: Curves.fastOutSlowIn);
    }
    _reveal(effectiveValue);
  }

  /// 同一组实测边界，画线时相对标题栏，滚动时相对视口。不假设等宽或从左到右。
  Rect? _bounds(double page, [RenderObject? viewport]) {
    final track = viewport ?? _track.currentContext?.findRenderObject();
    if (track == null || widget.tabs.isEmpty) return null;
    Rect? at(int index) {
      final key = widget.tabs[index].value;
      final box = _anchors[key]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return null;
      return box.localToGlobal(.zero, ancestor: track) & box.size;
    }

    final p = page.clamp(0.0, (widget.tabs.length - 1).toDouble());
    final from = p.floor();
    return p == from ? at(from) : Rect.lerp(at(from), at(from + 1), p - from);
  }

  /// 点击、键盘移焦和滑动翻页复用同一可见范围。手势跟手时不叠加滚动动画。
  void _scrollToTab(double page, {bool active = true, bool follow = false}) {
    final context = _anchors[widget.tabs[page.floor()].value]?.currentContext;
    if (context == null) return;
    final scroll = Scroll.of(context);
    if (scroll.maxScrollExtent <= 0) return;
    final rect = _bounds(page, RenderAbstractViewport.of(context.findRenderObject()));
    if (rect == null) return;
    // 短标题至少露出半个最小项，长标题按自身宽度留 40%。空间不足时优先保住当前项。
    final center = widget.centerActive && active;
    final peek = math.max(widget.minTabWidth / 2, rect.width * .4);
    final halfGap = (scroll.viewportDimension - rect.width) / 2;
    final room = center ? 0.0 : math.max(0.0, halfGap - peek);
    final dx = rect.left - rect.left.clamp(halfGap - room, halfGap + room);
    final offset = scroll.axisDirection == .left ? scroll.offset - dx : scroll.offset + dx;
    final target = offset.clamp(scroll.minScrollExtent, scroll.maxScrollExtent);
    if (follow) {
      if ((scroll.offset - target).abs() > .01) scroll.jumpTo(target);
      return;
    }
    final duration = _duration;
    scroll.animateTo(
      target,
      duration: center || duration == Duration.zero ? duration : const .new(milliseconds: 160),
      curve: Curves.ease,
    );
  }
}

/// 指示条直接监听标题共用的位置，不依赖正文重建。
class _TabPainter extends CustomPainter {
  _TabPainter(this.position, this.bounds, this.indicator) : super(repaint: position);

  final AnimationController position;
  final Rect? Function(double) bounds;
  final TabIndicator indicator;

  @override
  void paint(Canvas canvas, Size size) {
    if (bounds(position.value) case final rect?) indicator(canvas, rect);
  }

  @override
  bool shouldRepaint(_TabPainter old) => old.indicator != indicator || old.bounds != bounds;
}
