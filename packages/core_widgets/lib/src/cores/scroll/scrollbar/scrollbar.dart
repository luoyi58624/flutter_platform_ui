import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';

import '../../../../flutter_widgets.dart';

import '../../../events/event.dart' show Event;
import '../../../foundation/haptics.dart' show TouchHaptics;
import '../../div/index.dart' show Div, ThemeModeProvider;
import '../../div/event/index.dart' show PointerEventDetails;
import '../position.dart' show ScrollHostPosition;
import '../scroll.dart' show ScrollState, ScrollInternals;

part 'painter.dart';
part 'view.dart';
part 'drag.dart';

/// 在滚动宿主的环境中选择滚动条实现。
typedef ScrollbarBuilder = Scrollbar Function(BuildContext context);

/// 滚动容器的悬浮滚动条，不额外占用布局空间。
///
/// 鼠标按下轨道立即定位并可继续拖动。手指或触控笔长按滑块后才开始拖动。
/// 将同一份配置传给多个 Scroll 也不会共享状态。每个方向使用宿主已有的滚动位置，
/// 无可滚动范围时不绘制、不拦截输入。默认按平台选择样式，传入 [NoScrollbar] 可关闭。
@immutable
class Scrollbar {
  const Scrollbar({
    this.alwaysVisible = false,
    this.interactive = true,
    this.thumbColor,
    this.hoverColor,
    this.trackHoverThumbColor,
    this.dragColor,
    this.trackColor,
    this.thickness = 6,
    this.activeThickness,
    this.radius = 4,
    this.thumbShape,
    this.minThumbLength = 18,
    this.mainAxisMargin = 0,
    this.crossAxisMargin = 0,
    this.fadeDelay = const .new(milliseconds: 600),
    this.fadeDuration = const .new(milliseconds: 200),
  }) : assert(thickness > 0 && thickness < double.infinity),
       assert(activeThickness == null || (activeThickness >= thickness && activeThickness < double.infinity)),
       assert(radius >= 0 && radius < double.infinity),
       assert(minThumbLength >= 0 && minThumbLength < double.infinity),
       assert(mainAxisMargin >= 0 && mainAxisMargin < double.infinity),
       assert(crossAxisMargin >= 0 && crossAxisMargin < double.infinity);

  /// 有滚动范围时是否常驻；否则仅在滚动、悬停和拖动时出现。
  final bool alwaysVisible;

  /// 是否允许鼠标直接操作和触摸长按拖动。关闭时只显示进度，不拦截正文。
  final bool interactive;

  /// 常态滑块颜色。未指定时按子树的明暗主题选择默认颜色。
  final Color? thumbColor;

  /// 悬停颜色，未指定时沿用显式指定的 [thumbColor]。
  final Color? hoverColor;

  /// 鼠标位于轨道空白处时的滑块颜色。未指定时沿用常态颜色。
  final Color? trackHoverThumbColor;

  /// 拖动颜色，优先于悬停颜色。
  final Color? dragColor;

  /// 轨道底色，默认透明。
  final Color? trackColor;

  /// 常态滑块厚度。
  final double thickness;

  /// 悬停和按住时的厚度，默认与 [thickness] 相同。
  final double? activeThickness;

  /// 滑块圆角半径。
  final double radius;

  /// 指定时替代 [radius] 绘制滑块，沿用同一轨道、拖动和矩形命中范围。
  /// 只绘制滑块本身；例如紧凑的桌面轨道可向内留出物理像素，而不丢失边缘拖动。
  final OutlinedBorder? thumbShape;

  /// 滑块最短长度，短视口下自动收缩，保留拖动行程。
  final double minThumbLength;

  /// 滑块距轨道两端的距离。
  final double mainAxisMargin;

  /// 滑块距视口外沿的距离。
  final double crossAxisMargin;

  /// 滚动停止或指针离开后保留的时间。
  final Duration fadeDelay;

  /// 淡入和淡出各自的时长。
  final Duration fadeDuration;

  /// 滑块显隐曲线，平台样式可按需覆写。
  Curve get fadeCurve => Curves.linear;

  /// 显式颜色按拖动、悬停、常态依次回退，未指定时使用当前状态的主题色。
  Color resolveThumbColor(BuildContext context, {required bool hovered, required bool dragging}) {
    if (dragging && dragColor != null) return dragColor!;
    if ((hovered || dragging) && hoverColor != null) return hoverColor!;
    if (thumbColor != null) return thumbColor!;
    final dark = ThemeModeProvider.isDark(context);
    if (dragging) return dark ? const .new(0xd1ffffff) : const .new(0xb3000000);
    if (hovered) return dark ? const .new(0xa8ffffff) : const .new(0x8a000000);
    return dark ? const .new(0x80ffffff) : const .new(0x66000000);
  }

  /// 直接使用 [state] 的 [axis] 轴 装饰 [child]，不另建滚动位置。
  Widget build(BuildContext context, Widget child, ScrollState state, Axis axis) {
    assert(!fadeDelay.isNegative && !fadeDuration.isNegative);
    final position = state.positionOf(axis);
    if (position == null) return child;
    return _ScrollbarView(position: position, direction: position.axisDirection, config: this, child: child);
  }
}

/// 关闭单个容器的滚动条，不影响子树中其他滚动容器。
class NoScrollbar extends Scrollbar {
  const NoScrollbar();

  @override
  Widget build(BuildContext context, Widget child, ScrollState state, Axis axis) => child;
}
