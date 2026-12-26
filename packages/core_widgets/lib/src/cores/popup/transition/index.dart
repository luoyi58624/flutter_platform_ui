import 'dart:math' as math;

import 'package:flutter/animation.dart' show Animation;

import '../../../../flutter_widgets.dart';
import '../../../extensions/axis.dart' show AxisDirectionExt;
import '../../../extensions/geometry.dart' show OffsetExt;
import '../../../styles/style/style.dart' show Style, Transform;
import '../../div/index.dart' show Div;
import '../geometry.dart' show PopupGeometry;
import '../popup.dart' show Popup;

part 'connected.dart';
part 'expand.dart';
part 'slide.dart';

/// 让嵌套面板跟随祖先弹窗退场的可选过渡协议。
///
/// 自身关闭时正常反向播放；祖先关闭时定格当前布局，由最外层的退场动画控制透明度。
abstract interface class PopupExitFollower implements PopupTransition {
  /// 将父面板从当前位置开始的退场进度映射为透明度，初值应为 1。
  Animation<double> followExit(Animation<double> parent);
}

/// 元素和指针弹窗共用的过渡。实例只存配置，各面板的进度由 [Popup] 独立驱动。
@immutable
abstract class PopupTransition {
  /// 继承后实现 [build]；自定义过渡未指定退场时长时沿用进场时长。
  const PopupTransition({this.duration = const Duration(milliseconds: 150), this._reverseDuration});

  /// 从触发器的锚点平移并按两轴尺寸比例展开，时长随面板占屏比例调整。
  const factory PopupTransition.connected() = _Connected;

  /// 按翻转后的实际方向单轴展开，保持交叉轴尺寸。居中或无定位信息时纵向展开。
  const factory PopupTransition.expand({Duration duration, Duration? reverseDuration, double? begin}) = _Expand;

  /// 从靠近目标的一侧滑入并淡入，偏移量 [distance] 使用逻辑像素。
  const factory PopupTransition.slide({Duration duration, Duration? reverseDuration, double distance, Curve curve}) =
      _Slide;

  /// 进场时长。
  final Duration duration;

  final Duration? _reverseDuration;

  /// 退场时长。
  Duration get reverseDuration => _reverseDuration ?? duration;

  /// 包装这一层面板。按需使用 [Popup.of] 操作弹窗，[Popup.watch] 读取实际定位。
  /// [animation] 属于当前面板；切换指针位置时，退场和进场面板不共用进度。
  Widget build(BuildContext context, Animation<double> animation, Widget child);

  /// 在外壳内部对整块内容执行过渡，与 [build] 共用当前面板的动画。默认不附加效果。
  Widget buildContent(BuildContext context, Animation<double> animation, Widget child) => child;
}
