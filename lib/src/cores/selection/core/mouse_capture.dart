/// 原生窗口由 Flutter 的平台适配层捕获拖动中的鼠标。
class SelectionMouseCapture {
  /// 跟踪命中选区的鼠标，捕获丢失时结束当前操作。
  void capture(int viewId, void Function() onLost) {}

  /// 结束本次拖选的捕获。
  void release() {}

  /// 释放会话使用的监听。
  void dispose() {}
}
