import 'package:flutter/foundation.dart' show internal;

import '../../../../../../flutter_widgets.dart';

import '../../../element/element.dart' show DivElement, DivInheritance;

/// 构建读者离树时立即撤销订阅，不等待源再次变化。
@internal
abstract interface class BuildDependencySource {
  void removeBuildDependent(Element dependent);
}

/// 普通 Flutter 读者共享的离树回调。不提供样式、不持有宿主，也不参与主题捕获。
@internal
final class BuildLifetime extends InheritedWidget {
  const BuildLifetime({super.key, required super.child});

  /// 只有首次向一个源订阅时登记。Div 有自己的离树入口，不需要框架代管。
  static void track(Element reader, BuildDependencySource source) {
    if (reader is DivElement) {
      reader.trackSource(source);
      return;
    }
    final lifetime = reader.getElementForInheritedWidgetOfExactType<BuildLifetime>();
    if (lifetime != null) reader.dependOnInheritedElement(lifetime, aspect: source);
  }

  @override
  InheritedElement createElement() => _LifetimeElement(this);

  @override
  bool updateShouldNotify(BuildLifetime oldWidget) => false;
}

final class _LifetimeElement extends InheritedElement {
  _LifetimeElement(BuildLifetime super.widget);

  @override
  void updateDependencies(Element dependent, Object? aspect) {
    final source = aspect as BuildDependencySource;
    final sources = getDependencies(dependent);
    if (sources == null) {
      setDependencies(dependent, source);
    } else if (sources is BuildDependencySource) {
      if (sources != source) setDependencies(dependent, <BuildDependencySource>{sources, source});
    } else {
      (sources as Set<BuildDependencySource>).add(source);
    }
  }

  @override
  void removeDependent(Element dependent) {
    final sources = getDependencies(dependent);
    super.removeDependent(dependent);
    if (sources is BuildDependencySource) {
      sources.removeBuildDependent(dependent);
    } else if (sources is Set<BuildDependencySource>) {
      for (final source in sources) {
        source.removeBuildDependent(dependent);
      }
    }
  }
}
