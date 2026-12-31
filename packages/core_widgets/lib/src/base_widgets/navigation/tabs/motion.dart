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

  /// 读取实际标题边界，不假设等宽或从左到右。绘制和滚动都使用这一个矩形。
  Rect? _bounds(double page) {
    final track = _track.currentContext?.findRenderObject() as RenderBox?;
    if (track == null || !track.hasSize || widget.tabs.isEmpty) return null;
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

  void _followPage(double page) {
    final context = _track.currentContext;
    if (context == null) return;
    final scroll = Scroll.of(context);
    if (scroll.maxScrollExtent <= 0) return;
    final rect = _bounds(page);
    if (rect == null) return;
    // 动画帧可能早于本轮布局，RTL 也沿用滚动视口上次量好的内容宽度。
    final width = scroll.viewportDimension + scroll.maxScrollExtent - scroll.minScrollExtent;
    final left = scroll.axisDirection == .left ? width - rect.right : rect.left;
    final gap = scroll.viewportDimension - rect.width;
    final offset = widget.centerActive || gap < 0 ? left - gap / 2 : scroll.offset.clamp(left - gap, left);
    final target = offset.clamp(scroll.minScrollExtent, scroll.maxScrollExtent);
    if ((scroll.offset - target).abs() > .01) scroll.jumpTo(target);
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
