import 'package:flutter/foundation.dart' show ValueListenable;

import '../../../../flutter_widgets.dart' show BuildContext, Rect, Widget;

/// 构建本轮选区菜单或工具栏，返回的内容由选区宿主放入浮层。
typedef SelectionMenuBuilder = Widget Function(BuildContext context, SelectionMenuState state);

/// 菜单的打开方式。
enum SelectionMenuType { contextMenu, floatingToolbar }

/// 坐标使用全局逻辑像素。右键的 anchor 是零面积矩形；handleHeight 为向下避让量。
typedef SelectionMenuGeometry = ({Rect anchor, Rect viewport, double handleHeight});

/// 一次菜单展示的安全操作入口。关闭或切换来源后命令失效，不会修改下一轮选区。
abstract interface class SelectionMenuState {
  /// 触发菜单的交互方式。
  SelectionMenuType get type;

  /// 异步操作返回时可先检查有效性。命令本身还会再次校验。
  bool get isActive;

  /// 图片等非文本内容也可形成选区。
  bool get hasSelection;

  /// 没有可公开的纯文本时为 null。
  String? get selectedText;

  /// 自定义布局可只订阅几何变动。
  ValueListenable<SelectionMenuGeometry> get geometry;

  /// 宿主是否提供剪切（区别于当前可执行）。
  bool get supportsCut;

  /// 宿主是否提供粘贴。
  bool get supportsPaste;

  /// 当前可复制。
  bool get canCopy;

  /// 当前可剪切。
  bool get canCut;

  /// 允许尝试粘贴，不表示剪贴板一定有文本。
  bool get canPaste;

  /// 当前可全选。
  bool get canSelectAll;

  /// 当前可替换纯文本范围。
  bool get canReplace;

  /// 复制本轮范围。
  void copy();

  /// 剪切本轮范围。
  void cut();

  /// 向当前可编辑位置粘贴。
  void paste();

  /// 全选当前作用域。
  void selectAll();

  /// 仅替换仍有效的原范围。
  void replace(String text);

  /// 清空选区，与关闭菜单不是同一操作。
  void clearSelection();

  /// 关闭本轮面板，保留选区。
  void close();
}
