import 'package:el_annotation/el_annotation.dart' show $ElGenUtil, ElMergeModel;
import 'package:flutter/foundation.dart';

import '../internal/benchmark_probe.dart';

/// 级联继承的变量表；合并、共享与同值稳定化沿用旧样式系统。
@immutable
class InheritedVars {
  /// 创建变量表，调用方保证传入后不再修改。
  const InheritedVars([this.map = const {}]);

  /// 根节点与无声明子树共享的空表。
  static const InheritedVars empty = InheritedVars();

  /// 按键合并后的有效变量。
  final Map<Object, Object> map;

  /// 合并当前层声明，无声明或所有键值已存在时直接借用当前表。
  InheritedVars merge(Map<Object, Object>? local) {
    if (local == null || local.isEmpty) return this;
    if (_subsumes(map, local)) return this;
    assert((BenchmarkProbe.varBaseCopies += map.length) >= 0);
    return InheritedVars($ElGenUtil.mergeMapValues(map, local, ElMergeModel.mergeValue));
  }

  static bool _subsumes(Map<Object, Object> base, Map<Object, Object> local) {
    for (final entry in local.entries) {
      if (!$ElGenUtil.typedValueEquals(base[entry.key], entry.value)) return false;
    }
    return true;
  }

  /// 重新合并后若值不变，保留旧实例以截断后代传播。
  InheritedVars stabilize(InheritedVars previous) {
    if (identical(this, previous)) return previous;
    return this == previous ? previous : this;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! InheritedVars) return false;
    assert(++BenchmarkProbe.varTableChecks > 0);
    return $ElGenUtil.typedMapEquals(map, other.map);
  }

  @override
  int get hashCode => _varsHashCache[this] ??= $ElGenUtil.typedMapHash(map);
}

final Expando<int> _varsHashCache = Expando<int>('elInheritedVarsHash');
