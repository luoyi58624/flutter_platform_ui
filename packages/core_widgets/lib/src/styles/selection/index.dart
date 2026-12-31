import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;

import '../../../flutter_widgets.dart';
import 'handle/index.dart';
import 'magnifier/index.dart';
import 'menu_state.dart';
import 'menus.dart';

/// 文档和编辑器共用的选区样式。覆写单项即可定制，返回 null 时关闭相应控件。
@immutable
class SelectionStyle {
  /// 不指定 [feedbackPlatform] 时随设备。品牌预设可同时切换镜框外观与跟随方式。
  const SelectionStyle({this._feedbackPlatform});

  final TargetPlatform? _feedbackPlatform;

  /// 仅决定选区反馈的外观、定位和动效，不改变输入设备识别、编辑命令或剪贴板行为。
  TargetPlatform get feedbackPlatform => _feedbackPlatform ?? defaultTargetPlatform;

  bool get _ios => feedbackPlatform == .iOS;

  /// 句柄的图形、尺寸和锚点。拖动和触摸热区由选区宿主处理。
  SelectionHandleBuilder? get handleBuilder => _ios ? buildIosHandle : buildAndroidHandle;

  /// 选区用这个尺寸计算边界和句柄遮挡，再把它传给 [magnifierBuilder]。
  Size get magnifierSize => _ios ? const .new(80, 47.5) : const .new(100, 48);

  /// 镜框只负责绘制，采样位置和进退场动画由选区宿主计算。
  SelectionMagnifierBuilder? get magnifierBuilder => _ios ? buildIosMagnifier : buildAndroidMagnifier;

  /// 右键菜单。返回 null 时不拦截外层菜单。
  SelectionMenuBuilder? get contextMenuBuilder => SelectionMenus.contextMenu;

  /// 触屏选区工具栏。
  SelectionMenuBuilder? get floatingToolbarBuilder => SelectionMenus.toolbar;
}
