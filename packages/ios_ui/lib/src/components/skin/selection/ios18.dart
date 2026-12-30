part of 'index.dart';

extension on _SelectionState {
  /// 经典底板沿轨道平移，不随手指上下偏移或拉伸。
  _Indicator _ios18(Rect rect, Color rest) => (
    rect: rect,
    style: .new(borderRadius: .circular(widget.skin.selectionRadius), bgColor: rest, boxShadow: _restingShadow),
  );
}
