part of 'index.dart';

extension on AndroidDialogConfirm {
  /// 按钮按自身实际尺寸布局，面板留白独立计算；横屏软键盘出现时优先保留正文。
  double _m3ActionInset(BoxConstraints box, bool panel) => panel
      ? 8
      : box.maxHeight < 280
      ? 12
      : 24;
}
