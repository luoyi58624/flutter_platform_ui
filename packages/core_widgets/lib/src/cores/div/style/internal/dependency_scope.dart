import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

import '../../element/element.dart' show DivElement, DivInheritance;

/// build 依赖源在读者离树时释放对应登记。
@internal
abstract interface class BuildDependencySource {
  /// 移除读者，不要求源值再次变化。
  void removeBuildDependent(Element dependent);
}

/// 借框架生命周期清理样式订阅，不参与文本排版或渲染。
@internal
class StyleDependencyScope extends InheritedTheme {
  const StyleDependencyScope({super.key, required this.host, required super.child, this.captured = false});

  /// 当前子树所属的视图状态宿主。
  final DivElement host;

  /// 只有捕获后重放的作用域可能在不移动子树的情况下换宿主。
  final bool captured;

  /// 普通节点通过显式父子边收取帧；捕获作用域另行跟踪宿主身份，不重复订阅样式字段。
  static DivElement? maybeHostOf(BuildContext context, {bool inherit = false}) {
    final scope = context.getElementForInheritedWidgetOfExactType<StyleDependencyScope>();
    if (scope == null) return null;
    final data = scope.widget as StyleDependencyScope;
    if (inherit && data.captured) context.dependOnInheritedElement(scope);
    return data.host.mounted ? data.host : null;
  }

  /// 同一次读取复用找到的作用域登记退订关系，不跨读取或换父缓存。
  static Object? readVariable(BuildContext context, Object key) {
    final scope = context.getElementForInheritedWidgetOfExactType<StyleDependencyScope>();
    if (scope == null) return null;
    final host = (scope.widget as StyleDependencyScope).host;
    if (!host.mounted) return null;
    return host.readVariableForBuild(context as Element, key, scope);
  }

  /// 已知作用域时直接登记；文本、选区等独立来源仍按读者所在位置查找。
  static void dependOnBuildSource(Element dependent, BuildDependencySource source, InheritedElement? scope) {
    scope ??= dependent.getElementForInheritedWidgetOfExactType<StyleDependencyScope>();
    if (scope != null) dependent.dependOnInheritedElement(scope, aspect: source);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => StyleDependencyScope(host: host, captured: true, child: child);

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
      // 身份订阅不占用来源槽，也不覆盖同一读者的状态或变量依赖。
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
  void notifyDependent(StyleDependencyScope oldWidget, Element dependent) {
    // 同一 Element 原位接收另一份捕获主题时，不会先调用 removeDependent。
    if (!identical(oldWidget.host, (widget as StyleDependencyScope).host)) {
      _unsubscribe(dependent);
      setDependencies(dependent, null);
    }
    super.notifyDependent(oldWidget, dependent);
  }

  @override
  void removeDependent(Element dependent) {
    _unsubscribe(dependent);
    super.removeDependent(dependent);
  }

  void _unsubscribe(Element dependent) {
    final sources = getDependencies(dependent);
    if (sources is BuildDependencySource) {
      sources.removeBuildDependent(dependent);
    } else if (sources is Set<BuildDependencySource>) {
      for (final source in sources) {
        source.removeBuildDependent(dependent);
      }
    }
  }
}
