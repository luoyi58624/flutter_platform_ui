part of 'index.dart';

extension on AndroidDialogConfirm {
  /// 24 的面板留白里已有 4 属于按钮热区。横屏软键盘出现时优先保留正文。
  double _m3ActionInset(BoxConstraints box, bool panel) => panel
      ? 4
      : box.maxHeight < 280
      ? 8
      : 20;
}
