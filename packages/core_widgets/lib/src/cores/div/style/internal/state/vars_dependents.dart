import 'dart:collection';
import 'dart:typed_data';

import 'package:el_annotation/el_annotation.dart' show $ElGenUtil;
import 'package:flutter/foundation.dart' show internal;

import '../../../../../../flutter_widgets.dart' show Brightness, Element;
import '../../../../../foundation/benchmark_probe.dart';
import '../../engin/inherited_vars.dart';
import 'build_dependency_phase.dart';
import 'build_lifetime.dart';
import 'var_bucket.dart';

part 'var_index.dart';

/// 主题变量按读取方式订阅；文字、选区等普通表仍然直接按键查找。
/// 每次从对应的旧、新快照各自选表，切换主题但最终值相等时不通知。
extension _DependencyValue on Map<Object, Object> {
  Object? valueFor(Object aspect) {
    final vars = this;
    if (vars is! ThemeVars) return vars[aspect];
    final (key, brightness, reverse) = aspect as (Object, Brightness?, bool);
    final dark = brightness == null ? vars.isDark != reverse : brightness == .dark;
    return (dark ? vars.dark : vars.light)[key];
  }
}

/// build 侧变量依赖的注册与派发，由 DivElement 在首次读取时懒建。
@internal
class VarsBuildDependents implements BuildDependencySource {
  /// 以当前已提交变量表为初始派发基准创建。
  VarsBuildDependents(this._vars);

  // 每行一个 Div 时通常只有一个读者。单读者不分配编号表，单键直接存引用。
  Element? _only;
  Object? _first;
  Set<Object>? _more;
  _VarIndex? _index;

  /// 最近一次提交的变量表。
  Map<Object, Object> _vars;

  /// 延期跨越多次提交，按 Element 而非可复用槽号记录首次已见的值。
  Map<Element, Map<Object, Object?>>? _pending;
  bool _disposed = false;

  /// 完整的选表条件与键一起登记，用户自己的 record 键也原样保留。
  Object? readVariable(Element reader, Object key, Brightness? brightness, bool reverse) {
    final aspect = (key, brightness, reverse);
    register(reader, aspect);
    return _vars.valueFor(aspect);
  }

  /// 合并实际读取的键。回调补读只能增加新键，不能覆盖已延期键的原始基线。
  void register(Element reader, Object aspect) {
    if (_disposed) return;
    _pending?[reader]?.putIfAbsent(aspect, () => _vars.valueFor(aspect));
    var index = _index;
    if (index == null) {
      final only = _only;
      if (only == null) {
        BuildLifetime.track(reader, this);
        _only = reader;
        _first = aspect;
        return;
      }
      if (identical(only, reader)) {
        if (_first == null) {
          _first = aspect;
        } else if (_first != aspect) {
          (_more ??= HashSet<Object>()).add(aspect);
        }
        return;
      }
      // 首个读者可能刚被通知、尚未重新读取，此时只迁移空登记。
      assert(++BenchmarkProbe.buildDependencyIndexes > 0);
      index = _index = _VarIndex()..attach(only);
      if (_first != null) index.register(only, _first!, this);
      for (final key in _more ?? const <Object>{}) {
        index.register(only, key, this);
      }
      _only = null;
      _first = null;
      _more = null;
    }
    index.register(reader, aspect, this);
  }

  /// 读者离树时立即移除强引用，重挂后的首次读取会重新登记。
  @override
  void removeBuildDependent(Element dependent) {
    if (identical(_only, dependent)) {
      _only = null;
      _first = null;
      _more = null;
    } else {
      final index = _index;
      if (index != null) {
        index.remove(dependent);
        if (index.isEmpty) _index = null;
      }
    }
    _pending?.remove(dependent);
  }

  /// 上游已完成级联；未订阅的键无需比较，但每次都要提交新表以便后续补读。
  void notifyCommit(Map<Object, Object> vars) {
    if (_disposed || identical(_vars, vars)) return;
    final previous = _vars;
    _vars = vars;
    final index = _index;
    if (index != null) {
      index.notify(previous, vars, this);
      return;
    }
    final first = _first;
    if (first == null) return;
    if (!$ElGenUtil.typedValueEquals(previous.valueFor(first), vars.valueFor(first)) ||
        (_more?.any((key) => !$ElGenUtil.typedValueEquals(previous.valueFor(key), vars.valueFor(key))) ?? false)) {
      _dispatch(_only!, previous, null);
    }
  }

  /// 命中只代表本次提交有变化。延期后若值回到各自基线，保留依赖而不重建。
  void _dispatch(Element element, Map<Object, Object> previous, _VarReader? slot) {
    if (_disposed) return;
    if (!element.mounted) {
      removeBuildDependent(element);
    } else if (BuildDependencyPhase.canMarkDependent(element)) {
      final baseline = _pending?.remove(element);
      if (baseline == null || _changed(baseline)) _requestBuild(element, slot);
    } else {
      final pending = _pending ??= _scheduleFlush();
      pending.putIfAbsent(
        element,
        () => slot != null
            ? _index!.snapshot(slot, previous)
            : {
                _first!: previous.valueFor(_first!),
                for (final key in _more ?? const <Object>{}) key: previous.valueFor(key),
              },
      );
    }
  }

  void _requestBuild(Element reader, _VarReader? slot) {
    // 仅在实际通知前清本源足迹。已 dirty 或 LayoutBuilder 仍要重新收集。
    if (slot == null) {
      _first = null;
      _more = null;
    } else {
      _index!.clear(slot);
    }
    reader.markNeedsBuild();
  }

  /// Element 销毁时释放读者与待派发内容，之后所有入口不再生效。
  void dispose() {
    _disposed = true;
    _vars = const {};
    _only = null;
    _first = null;
    _more = null;
    _index = null;
    _pending = null;
  }

  Map<Element, Map<Object, Object?>> _scheduleFlush() {
    BuildDependencyPhase.scheduleFlush((_) {
      final pending = _pending;
      _pending = null;
      if (pending == null) return;
      for (final MapEntry(key: element, value: baseline) in pending.entries) {
        final slot = _index?._readers[element];
        if ((slot != null || identical(element, _only)) && element.mounted && _changed(baseline)) {
          _requestBuild(element, slot);
        }
      }
    });
    return {};
  }

  bool _changed(Map<Object, Object?> baseline) {
    for (final entry in baseline.entries) {
      if (!$ElGenUtil.typedValueEquals(entry.value, _vars.valueFor(entry.key))) return true;
    }
    return false;
  }
}
