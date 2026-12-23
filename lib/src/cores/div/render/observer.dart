import 'package:flutter/foundation.dart' show Listenable, VoidCallback;
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../style/style.dart' show ElBorder;
import 'view.dart' show ElRenderView, ViewStateRenderAccess;

/// 自绘 Widget 在渲染阶段读取相邻 ElView 的外观，或订阅交互变化。
extension type ElViewRenderObserver._(ElRenderView _host) {
  /// 目标是 ElView 的渲染节点时返回只读观察入口。
  static ElViewRenderObserver? from(Object? target) => target is ElRenderView ? ElViewRenderObserver._(target) : null;

  /// 当前帧绘制的边框，包括状态过渡的中间值。
  ElBorder? get border => _host.committedResolvedStyle.box.border;

  /// 节点声明的辅助技术属性。
  SemanticsProperties? get semantics => _host.semantics?.properties;

  /// 自绘图标使用的有效字号、颜色与字重。
  ({double? size, Color? color, double? weight}) get iconStyle {
    final style = _host.committedResolvedStyle;
    final text = style.inheritedText;
    final weight =
        text.fontVariationSettings?.where((axis) => axis.axis == 'wght').lastOrNull?.value ??
        text.fontWeight?.value.toDouble();
    return (size: style.inheritedBox.iconSize, color: style.inheritedBox.iconColor, weight: weight);
  }

  /// 样式提交后的通知，适用于依赖继承图标外观的渲染对象。
  Listenable get styleChanges => _host.ensureCascadeBridgeChanges();

  /// 影响相邻交互控件绘制的状态。
  ({bool disabled, bool pressed, bool focusVisible, bool hovered}) get interaction => (
    disabled: _host.internalStateHas(.disabled),
    pressed: _host.internalStateHas(.pressed),
    focusVisible: _host.internalStateHas(.focusVisible),
    hovered: _host.internalStateHas(.hovered),
  );

  /// 订阅 interaction 中任一状态位的变化。
  void addInteractionListener(VoidCallback listener) =>
      _host.stateSource.addListener(listener, states: const {.disabled, .pressed, .focusVisible, .hovered});

  /// 停止监听此渲染节点的交互状态。
  void removeInteractionListener(VoidCallback listener) => _host.stateSource.removeListener(listener);
}
