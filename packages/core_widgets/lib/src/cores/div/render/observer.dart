import 'package:flutter/foundation.dart' show Listenable, VoidCallback;
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../../../flutter_widgets.dart' show BuildContext, Element;
import '../style/dependency_scope.dart' show StyleDependencyScope;
import '../style/state/vars_dependents.dart' show VarsBuildDependents;
import '../../../styles/style/style.dart' show Border;
import 'div.dart' show RenderDiv, RenderDivStateAccess;

/// 自绘 Widget 在渲染阶段读取相邻 Div 的外观，或订阅交互变化。
extension type DivRenderObserver._(RenderDiv _host) {
  /// 查找最近的级联宿主，不订阅变化。跨渲染边界时也遵循样式继承关系。
  static RenderDiv? maybeHostOf(BuildContext context) => StyleDependencyScope.maybeHostOf(context);

  /// 目标是 Div 的渲染节点时返回只读观察入口。
  static DivRenderObserver? from(Object? target) => target is RenderDiv ? DivRenderObserver._(target) : null;

  /// 当前帧绘制的边框，包括状态过渡的中间值。
  Border? get border => _host.committedResolvedStyle.box.border;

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

/// 将渲染阶段提交的单项样式安全地同步给 Widget，避免在布局过程中直接触发构建。
/// 在 [DivRenderObserver.styleChanges] 回调中调用 [update]，由持有者在销毁时调用 [dispose]。
final class DivStyleBinding<T extends Object> {
  final _dependents = VarsBuildDependents({});

  /// 在 build 中登记依赖，仅当提交值发生变化时通知读者。
  void dependOn(BuildContext context) => _dependents.register(context as Element, #value);

  /// 提交最新的样式值，同一帧内的延迟通知会合并。
  void update(T value) => _dependents.notifyCommit({#value: value});

  /// 解除全部订阅。
  void dispose() => _dependents.dispose();
}
