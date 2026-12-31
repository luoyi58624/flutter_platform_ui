part of 'index.dart';

extension on _SelectionState {
  Widget _classicMotion(_Plate plate, Widget Function(_Plate, Rect, double) paint) {
    if (plate.dragging) return paint(plate, plate.rect, 0);
    return TweenAnimationBuilder<Rect?>(
      tween: RectTween(begin: _lastDrawn ?? plate.rect, end: plate.rect),
      duration: .new(milliseconds: plate.pressed ? 140 : 310),
      curve: plate.pressed ? Curves.easeOutCubic : Curves.easeOutBack,
      builder: (_, rect, _) => paint(plate, rect!, 0),
    );
  }

  /// 经典底板沿轨道平移，不随手指上下偏移或拉伸。
  _Indicator _ios18(Rect rect, Color rest) => (
    rect: rect,
    style: .new(borderRadius: .circular(widget.skin.selectionRadius), bgColor: rest, boxShadow: _restingShadow),
  );
}
