import 'dart:collection';

import 'package:el_annotation/el_annotation.dart' show $ElGenUtil;
import 'package:flutter/foundation.dart' show internal;

import '../../../../../flutter_widgets.dart' show Element;
import '../dependency_scope.dart';
import 'build_dependency_phase.dart';

/// build 侧变量依赖的注册与派发，由 render 在首次读取时懒建。
@internal
class VarsBuildDependents implements BuildDependencySource {
  /// 以当前已提交变量表为初始派发基准创建。
  VarsBuildDependents(this._vars);

  /// Element → 当前订阅的变量键；只有本源通知重建时才开始重新收集。
  final Map<Element, Set<Object>> _dependents = <Element, Set<Object>>{};

  /// 最近一次提交的变量表。
  Map<Object, Object> _vars;

  /// 各延期读者关心的变量键与已见值，用于合并一帧内的多次提交。
  Map<Element, Map<Object, Object?>>? _pending;

  bool _disposed = false;

  /// 合并实际读取的键，普通回调不能撤销构建已建立的订阅。
  void register(Element reader, Object aspect) {
    if (_disposed) return;
    // 不能把回调读到的新值当成界面已经更新；既有键保留首次延期通知的基线。
    // 延期期间首次订阅的键以读取时的当前值为基线，避免制造额外通知。
    _pending?[reader]?.putIfAbsent(aspect, () => _vars[aspect]);
    var aspects = _dependents[reader];
    if (aspects == null) {
      StyleDependencyScope.dependOnBuildSource(reader, this);
      _dependents[reader] = aspects = HashSet<Object>();
    }
    aspects.add(aspect);
  }

  /// 读者离树时立即移除强引用，重挂后的首次读取会重新登记。
  @override
  void removeBuildDependent(Element dependent) {
    _dependents.remove(dependent);
    _pending?.remove(dependent);
  }

  /// 接收 render 提交的变量表，仅通知读取值发生变化的后代。
  void notifyCommit(Map<Object, Object> vars) {
    if (_disposed) return;
    final previous = _vars;
    if ($ElGenUtil.typedMapEquals(previous, vars)) return;
    _vars = vars;

    List<Element>? dead;
    _dependents.forEach((element, aspects) {
      if (!element.mounted) {
        (dead ??= <Element>[]).add(element);
        return;
      }
      if (!_aspectsChanged(previous, vars, aspects)) return;
      if (BuildDependencyPhase.canMarkDependent(element)) {
        final pendingBaseline = _pending?.remove(element);
        if (pendingBaseline == null || _aspectsChanged(pendingBaseline, vars, aspects)) {
          _requestBuild(element, aspects);
        }
      } else {
        final pending = _pending ??= _scheduleFlush();
        pending.putIfAbsent(element, () => {for (final aspect in aspects) aspect: previous[aspect]});
      }
    });
    dead?.forEach(removeBuildDependent);
  }

  void _requestBuild(Element reader, Set<Object> aspects) {
    // 仅在实际通知重建前清本源足迹，随后读取重新登记；已 dirty 的读者同样有待执行构建。
    // 不依赖 dirty 判断构建阶段，LayoutBuilder 由自身 markNeedsBuild 安排布局构建。
    // 外部原因触发的构建不可观测，弃用键首次变化允许多一次校准，之后不再保留。
    aspects.clear();
    reader.markNeedsBuild();
  }

  /// render 销毁时释放读者与待派发内容，之后所有入口不再生效。
  void dispose() {
    _disposed = true;
    _dependents.clear();
    _pending = null;
  }

  Map<Element, Map<Object, Object?>> _scheduleFlush() {
    BuildDependencyPhase.scheduleFlush((_) {
      final pending = _pending;
      _pending = null;
      if (pending == null) return;
      for (final MapEntry(key: element, value: baseline) in pending.entries) {
        final aspects = _dependents[element];
        if (aspects != null && element.mounted && _aspectsChanged(baseline, _vars, aspects)) {
          _requestBuild(element, aspects);
        }
      }
    });
    return {};
  }

  /// 直接按键比较新旧值，不解析键名或变量别名。
  static bool _aspectsChanged(Map<Object, Object?> old, Map<Object, Object> next, Set<Object> dependencies) {
    for (final key in dependencies) {
      if (!$ElGenUtil.typedValueEquals(old[key], next[key])) return true;
    }
    return false;
  }
}
