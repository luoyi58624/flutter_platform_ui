import 'package:material2_ui/src/core.dart';
import 'package:flutter/painting.dart' as flutter show BoxShadow;

/// Material 2 阴影预设，直接用于 Style.boxShadow。
///
/// 用居中的环境阴影和略向下的投影近似 Android 光照，不随屏幕位置移动光源。
abstract final class M2Shadow {
  /// 通用投影层级，0 关闭，24 及以上使用对话框阴影。
  ///
  /// 常用层级直接复用预设，其他层级（含小数）逐层插值，不依赖引擎光源。
  static List<flutter.BoxShadow> elevation(double level) {
    assert(level.isFinite && level >= 0);
    if (level <= 0) return const [];
    for (var i = 1; i < _levels.length; i++) {
      final (to, upper) = _levels[i];
      if (level == to) return upper;
      if (level < to) {
        final (from, lower) = _levels[i - 1];
        return BoxShadow.lerpList(lower, upper, (level - from) / (to - from))!;
      }
    }
    return dialog;
  }

  static const _levels = <(double, List<BoxShadow>)>[
    (0, []),
    (1, card),
    (2, button),
    (4, buttonHover),
    (6, popup),
    (8, menu),
    (16, drawer),
    (24, dialog),
  ];

  /// 按比例缩放投影几何，适用于专用预设和展开动画。
  static List<BoxShadow> scale(List<BoxShadow> shadows, double factor) {
    if (factor == 1) return shadows;
    if (factor <= 0) return const [];
    return [for (final shadow in shadows) shadow.scale(factor)];
  }

  /// 普通卡片，阴影紧贴边缘。
  static const card = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 2),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 1), blurRadius: 3, spreadRadius: -.5),
  ];

  /// 顶栏下缘用短阴影压实边界，第二层向正文方向柔和扩散。
  static const appBar = [
    BoxShadow(color: Color(0x1F000000), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(color: Color(0x38000000), offset: Offset(0, 4), blurRadius: 8, spreadRadius: -1),
  ];

  /// 底栏向上投影，避免阴影落在屏幕外。
  static const bottomTabBar = [
    BoxShadow(color: Color(0x10000000), offset: Offset(0, -1), blurRadius: 3),
    BoxShadow(color: Color(0x1F000000), offset: Offset(0, -3), blurRadius: 10, spreadRadius: -1),
  ];

  /// 开关和滑块的圆形滑钮，交互光晕由组件另行绘制。
  static const thumb = [BoxShadow(color: Color(0x38000000), offset: Offset(0, 2), blurRadius: 5)];

  /// 浮起按钮。扁平、描边和禁用按钮不使用阴影。
  static const button = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 2),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 1.5), blurRadius: 3),
  ];

  /// 按钮悬停或获得键盘焦点。
  static const buttonHover = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 3),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 2), blurRadius: 6, spreadRadius: -.5),
  ];

  /// 按钮按下时进一步浮起。
  static const buttonPressed = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 4),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 4), blurRadius: 12, spreadRadius: -1),
  ];

  /// 普通浮层，例如文件预览、临时提示。
  static const popup = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 4),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 3), blurRadius: 9, spreadRadius: -1),
  ];

  /// 弹出菜单、右键菜单和下拉面板。
  static const menu = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 6),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 4), blurRadius: 13, spreadRadius: -1),
  ];

  /// 侧边抽屉，投影不偏向左右任意一侧。
  static const drawer = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 8),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 4), blurRadius: 24, spreadRadius: -2),
  ];

  /// 模态对话框，阴影向更大范围扩散。
  static const dialog = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 12),
    BoxShadow(color: Color(0x30000000), offset: Offset(0, 12), blurRadius: 38, spreadRadius: -4),
  ];
}
