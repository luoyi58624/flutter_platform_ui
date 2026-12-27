import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../../events/event.dart' show Event;
import '../../div/index.dart' show Div;
import '../../div/event/index.dart' show PointerEventDetails;
import '../position.dart' show ScrollHostPosition;

part 'painter.dart';
part 'view.dart';
part 'drag.dart';

/// 在滚动宿主的环境中选择滚动条实现。
typedef ScrollbarBuilder = Scrollbar Function(BuildContext context);

/// 点击滑块以外的轨道时如何滚动。
enum ScrollbarTrackTap {
  /// 往点击方向翻一页，保留一小段重叠内容。
  page,

  /// 将滑块中心移到点击处，可继续按住拖动。
  jump,

  /// 只有滑块可交互，轨道上的点击仍交给正文。
  none,
}

/// 滚动容器的悬浮滚动条，不额外占用布局空间。
///
/// 将同一份配置传给多个 Scroll 也不会共享状态。每个方向使用宿主已有的滚动位置，
/// 无可滚动范围时不绘制、不拦截输入。默认按平台选择样式，传入 [NoScrollbar] 可关闭。
@immutable
class Scrollbar {
  const Scrollbar({
    this.alwaysVisible = false,
    this.interactive = true,
    this.trackTap = ScrollbarTrackTap.page,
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
    this.fadeDelay = const Duration(milliseconds: 600),
    this.fadeDuration = const Duration(milliseconds: 200),
  }) : assert(thickness > 0 && thickness < double.infinity),
       assert(activeThickness == null || (activeThickness >= thickness && activeThickness < double.infinity)),
       assert(radius >= 0 && radius < double.infinity),
       assert(minThumbLength >= 0 && minThumbLength < double.infinity),
       assert(mainAxisMargin >= 0 && mainAxisMargin < double.infinity),
       assert(crossAxisMargin >= 0 && crossAxisMargin < double.infinity);

  /// 有滚动范围时是否常驻；否则仅在滚动、悬停和拖动时出现。
  final bool alwaysVisible;

  /// 关闭时只绘制提示，指针直接交给正文。
  final bool interactive;

  /// 点击轨道的行为，默认翻页。
  final ScrollbarTrackTap trackTap;

  /// 常态滑块颜色。
  final Color? thumbColor;

  /// 悬停颜色，未指定时沿用显式指定的 [thumbColor]。
  final Color? hoverColor;

  /// 鼠标在轨道空白处但未进入滑块时的滑块颜色。未指定时沿用原有轨道激活策略。
  /// 不改变拖动、翻页或点击定位的命中范围。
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

  /// 根据子树主题及交互状态决定滑块颜色。
  Color resolveThumbColor(BuildContext context, {required bool hovered, required bool dragging}) {
    if (dragging) return dragColor ?? hoverColor ?? thumbColor ?? const Color(0xaa777777);
    if (hovered) return hoverColor ?? thumbColor ?? const Color(0x99777777);
    return thumbColor ?? const Color(0x77777777);
  }

  /// 使用 [details] 的方向和控制器装饰 [child]，不要另建滚动位置。
  Widget build(BuildContext context, Widget child, ScrollableDetails details) {
    assert(!fadeDelay.isNegative && !fadeDuration.isNegative);
    final controller = details.controller;
    if (controller == null) return child;
    return _ScrollbarView(controller: controller, direction: details.direction, config: this, child: child);
  }
}

/// 关闭单个容器的滚动条，不影响子树中其他滚动容器。
class NoScrollbar extends Scrollbar {
  const NoScrollbar();

  @override
  Widget build(BuildContext context, Widget child, ScrollableDetails details) => child;
}
