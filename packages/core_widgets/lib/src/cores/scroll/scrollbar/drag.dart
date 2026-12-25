part of '../scrollbar.dart';

/// 一次按住滑块只创建一个滚动活动。直接定位宿主，不走正文手势的嵌套接力、
/// 回弹阻尼和松手惯性，也不对每次移动调用 jumpTo 反复派发开始和结束通知。
class _ThumbDrag extends ScrollActivity {
  _ThumbDrag(ScrollPositionWithSingleContext super.delegate, this.pointer, this.grab, this.onEnd);

  final int pointer;

  /// 按下位置在滑块内的比例。视口或虚拟列表估算长度改变时仍锚定这一点。
  final double grab;
  final VoidCallback onEnd;
  bool _ended = false;

  @override
  bool get isScrolling => true;

  @override
  bool get shouldIgnorePointer => false;

  @override
  double get velocity => 0;

  void move(double main, _TrackPainter painter) {
    if (_ended || painter.travel <= 0) return;
    final position = delegate as ScrollPositionWithSingleContext;
    final range = position.maxScrollExtent - position.minScrollExtent;
    if (!range.isFinite || range <= 0) return;
    final start = main - painter.mainAxisMargin - grab * painter.thumbLength;
    final visual = (start / painter.travel).clamp(0.0, 1.0);
    final fraction = axisDirectionIsReversed(position.axisDirection) ? 1 - visual : visual;
    delegate.setPixels(position.minScrollExtent + range * fraction);
  }

  /// 如果已被滚轮、程序跳转或新手势接管，不得停止后来的活动。
  void finish() {
    if (!_ended) delegate.goBallistic(0);
  }

  @override
  void dispose() {
    _ended = true;
    onEnd();
    super.dispose();
  }
}
