import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

import '../../render/div.dart' show RenderDiv, RenderDivStateAccess;

/// build 依赖源在读者离树时释放对应登记。
@internal
abstract interface class BuildDependencySource {
  /// 移除读者，不要求源值再次变化。
  void removeBuildDependent(Element dependent);
}

/// 借框架生命周期清理样式订阅，不参与文本排版或渲染。
@internal
class StyleDependencyScope extends InheritedTheme {
  const StyleDependencyScope({super.key, required this.host, required super.child});

  /// 当前子树所属的视图状态宿主。
  final RenderDiv host;

  /// 借继承表找到最近宿主，不登记状态依赖。
  static RenderDiv? maybeHostOf(BuildContext context) =>
      (context.getElementForInheritedWidgetOfExactType<StyleDependencyScope>()?.widget as StyleDependencyScope?)?.host;

  /// 同一次读取复用找到的作用域登记退订关系，不跨读取或换父缓存。
  static Object? readVariable(BuildContext context, Object key) {
    final scope = context.getElementForInheritedWidgetOfExactType<StyleDependencyScope>();
    if (scope == null) return null;
    final host = (scope.widget as StyleDependencyScope).host;
    return host.readVariableForBuild(context as Element, key, scope);
  }

  /// 已知作用域时直接登记；文本、选区等独立来源仍按读者所在位置查找。
  static void dependOnBuildSource(Element dependent, BuildDependencySource source, InheritedElement? scope) {
    scope ??= dependent.getElementForInheritedWidgetOfExactType<StyleDependencyScope>();
    if (scope != null) dependent.dependOnInheritedElement(scope, aspect: source);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => StyleDependencyScope(host: host, child: child);

  @override
  InheritedElement createElement() => _DependencyElement(this);

  @override
  bool updateShouldNotify(StyleDependencyScope oldWidget) => host != oldWidget.host;
}

class _DependencyElement extends InheritedElement {
  _DependencyElement(StyleDependencyScope super.widget);

  @override
  void updateDependencies(Element dependent, Object? aspect) {
    if (aspect is! BuildDependencySource) {
      // 状态读取沿用空 aspect，同时保留该读者已经登记的变量源。
      if (getDependencies(dependent) == null) super.updateDependencies(dependent, aspect);
      return;
    }
    // 单源读者不需要再分配 Set；混读变量、文本或选区样式时才升级。
    final sources = getDependencies(dependent);
    if (sources == null) {
      setDependencies(dependent, aspect);
    } else if (sources is BuildDependencySource) {
      if (sources != aspect) setDependencies(dependent, <BuildDependencySource>{sources, aspect});
    } else {
      (sources as Set<BuildDependencySource>).add(aspect);
    }
  }

  @override
  void removeDependent(Element dependent) {
    final sources = getDependencies(dependent);
    super.removeDependent(dependent);
    (widget as StyleDependencyScope).host.removeStateBuildDependent(dependent);
    if (sources is BuildDependencySource) {
      sources.removeBuildDependent(dependent);
    } else if (sources is Set<BuildDependencySource>) {
      for (final source in sources) {
        source.removeBuildDependent(dependent);
      }
    }
  }
}
