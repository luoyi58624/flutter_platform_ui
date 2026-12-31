/// 嵌套滚动的输入来源。鼠标和触控板可滚动内容，但不能触发仅限触摸的侧滑或关闭。
enum ScrollDeltaSource {
  /// 手指或触控笔直接拖动。
  touchDrag,

  /// 滚轮 / 触控板：按偏移增大的方向计，在平滑动画开始前分配位移。
  pointerScroll,

  /// 手势结束的惯性 ballistic，每帧写入 State 前先过链。
  fling,

  /// 触控板平移或滚动区显式启用的鼠标拖动。方向与 [touchDrag] 一致，不是滚轮信号。
  pointerDrag,
}
