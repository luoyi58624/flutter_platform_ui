import 'dart:collection';

import 'package:el_annotation/el_annotation.dart' show $ElGenUtil, ElMergeModel;
import 'package:flutter/foundation.dart';

import '../../../../foundation/benchmark_probe.dart';

/// 一次级联的两张完整变量表。明暗只决定默认读哪一张，不影响另一张的计算。
///
/// 作为只读 Map 存入 ResolvedStyle 的 vars 槽，保留手写 const Map 和 copyWith 的用法。
/// 对外读取当前表；引擎继承、动画和订阅则始终传递整个快照。
@immutable
final class ThemeVars extends UnmodifiableMapBase<Object, Object> {
  const ThemeVars(this.light, this.dark, this.isDark);

  static const empty = ThemeVars(InheritedVars.empty, InheritedVars.empty, false);

  /// 手写的完整表没有暗色覆盖，两套主题都从它开始。
  static ThemeVars of(Map<Object, Object> vars) {
    if (vars is ThemeVars) return vars;
    final table = InheritedVars.of(vars);
    return identical(table, InheritedVars.empty) ? empty : .new(table, table, false);
  }

  final InheritedVars light;
  final InheritedVars dark;
  final bool isDark;

  InheritedVars get current => isDark ? dark : light;

  @override
  Object? operator [](Object? key) => current[key];

  @override
  Iterable<Object> get keys => current.keys;

  ThemeVars select(bool? value) => value == null || value == isDark ? this : .new(light, dark, value);

  /// 沿用声明顺序。普通变量写两表，路径中含 onDark 的声明只写暗表。
  ThemeVars merge(Map<Object, Object>? local, {bool darkOnly = false}) {
    if (local == null || local.isEmpty) return this;
    return .new(darkOnly ? light : light.merge(local), dark.merge(local), isDark);
  }

  /// 分开稳定两表。不能因为当前表没变就丢掉未选中主题的更新。
  ThemeVars stabilize(ThemeVars previous) {
    if (identical(this, previous)) return previous;
    final nextLight = light.stabilize(previous.light);
    final nextDark = dark.stabilize(previous.dark);
    if (identical(nextLight, previous.light) && identical(nextDark, previous.dark)) {
      return previous.select(isDark);
    }
    return .new(nextLight, nextDark, isDark);
  }

  // 快照比较看两套数据和当前读值。仅选表位变化、结果相同，不算样式变化。
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeVars && light == other.light && dark == other.dark && current == other.current;

  @override
  int get hashCode => Object.hash(light, dark, current);
}

/// 单个主题的只读变量表。继承时不再包装或复制。
@immutable
final class InheritedVars extends UnmodifiableMapBase<Object, Object> {
  /// 声明与快照都约定传入后不再修改原表及其值。
  const InheritedVars([this._map = const {}]);

  /// 根节点与无声明子树共享的空表。
  static const InheritedVars empty = .new();

  /// 引擎产物直接复用。手写的 const 样式不能在构造时包装参数，
  /// 仅在第一次读取非默认原表时创建只读视图，同一原表只包装一次。
  static InheritedVars of(Map<Object, Object> vars) {
    if (identical(vars, const <Object, Object>{})) return empty;
    if (vars is InheritedVars) return vars;
    return _views[vars] ??= .new(vars);
  }

  static final _views = Expando<InheritedVars>();
  final Map<Object, Object> _map;

  @override
  Object? operator [](Object? key) => _map[key];

  @override
  Iterable<Object> get keys => _map.keys;

  @override
  int get length => _map.length;

  @override
  bool containsKey(Object? key) => _map.containsKey(key);

  // 覆盖层只留一层，限制读放大与历史快照的保留。
  static const _wide = 64;
  static const _limit = 8;
  static final _memos = Expando<_VarMemo>();

  // 只在共享基表或重复比较宽表时分配，纯继承首挂不增加字段。
  _VarMemo get _memo => _memos[this] ??= _VarMemo();

  /// 合并当前层声明，无声明或所有键值已存在时直接借用当前表。
  InheritedVars merge(Map<Object, Object>? local) {
    if (local == null || local.isEmpty) return this;
    if (identical(this, local)) return this;
    final map = _map;
    if (map.isEmpty) return .of(local);
    if (_subsumes(map, local)) return this;
    // 卡片等逐行只写一键时共享父表；父表本身不超过覆盖容量时仍直接合并。
    final share = map.length >= _wide || (local.length == 1 && map.length > _limit);
    if (share && local.length <= _limit) {
      final parent = map;
      final layer = parent is _Overlay ? parent : null;
      if ((layer?.own.length ?? 0) + local.length <= _limit) {
        final base = layer?.base ?? (_memo.base ??= _VarBase(parent));
        final own = <Object, Object>{...?layer?.own};
        var length = layer?.length ?? base.values.length;
        for (final entry in local.entries) {
          // 原表可能有自定义键比较器；模型的合并输入始终取本层写入之前的值。
          final old = parent[entry.key];
          if (!own.containsKey(entry.key) && !base.values.containsKey(entry.key)) length++;
          own[entry.key] = old == null ? entry.value : ElMergeModel.mergeValue(old, entry.value);
        }
        return .new(_Overlay(base, own, length));
      }
    }
    assert((BenchmarkProbe.varBaseCopies += map.length) >= 0);
    return .new($ElGenUtil.mergeMapValues(map, local, ElMergeModel.mergeValue));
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
    final a = _map;
    final b = other._map;
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    if (a is _Overlay && b is _Overlay) return a.sameValues(b);
    // 纯继承时，同一对不可变快照会被每个子宿主再次比较。
    final memo = a.length >= _wide ? _memo : null;
    if (memo != null && identical(memo.differentFrom, other._memo.token)) return false;
    assert(++BenchmarkProbe.varTableChecks > 0);
    final equal = $ElGenUtil.typedMapEquals(a, b);
    if (memo != null && !equal) memo.differentFrom = other._memo.token;
    return equal;
  }

  @override
  int get hashCode => _varsHashCache[this] ??= $ElGenUtil.typedMapHash(_map);
}

final Expando<int> _varsHashCache = Expando<int>('elInheritedVarsHash');

/// 令牌只用身份判等，不反向持有快照，连续提交不会串起历史版本。
final class _VarMemo {
  final token = Object();
  Object? differentFrom;
  _VarBase? base;
}

/// 同一父快照的所有稀疏覆盖共用一份标准键语义的基表，等价于旧合并的 Map.of。
final class _VarBase {
  _VarBase(Map<Object, Object> parent) : values = Map<Object, Object>.of(parent) {
    assert((BenchmarkProbe.varBaseCopies += parent.length) >= 0);
  }

  final Map<Object, Object> values;
  final _token = Object();
  Object? _previous;
  List<Object> _keys = const [];

  /// 只记录本表相对另一表不同的键。两侧覆盖合计最多 16 键，多一个就一定不等。
  /// 只保存本表拥有的键，另一份旧基表释放后无需主动清理。
  List<Object> differences(_VarBase other) {
    if (identical(this, other)) return const [];
    if (identical(_previous, other._token)) return _keys;
    assert(++BenchmarkProbe.varTableChecks > 0);
    final keys = <Object>[];
    for (final entry in values.entries) {
      if (!$ElGenUtil.typedValueEquals(entry.value, other.values[entry.key])) {
        keys.add(entry.key);
        if (keys.length > 2 * InheritedVars._limit) break;
      }
    }
    _previous = other._token;
    return _keys = keys;
  }
}

/// 有效值优先查覆盖层。覆盖不改变原键顺序，新键按局部声明顺序追加。
final class _Overlay extends UnmodifiableMapBase<Object, Object> {
  _Overlay(this.base, this.own, this.length);

  final _VarBase base;
  final Map<Object, Object> own;

  @override
  final int length;

  @override
  Object? operator [](Object? key) => own[key] ?? base.values[key];

  @override
  bool containsKey(Object? key) => own.containsKey(key) || base.values.containsKey(key);

  @override
  Iterable<Object> get keys sync* {
    yield* base.values.keys;
    for (final key in own.keys) {
      if (!base.values.containsKey(key)) yield key;
    }
  }

  /// 已知两张有效表等长，只需证明左边每项在右边都有同类型的相等值。
  /// 除两侧局部键外，其余差异必然出现在基表差异中，不依赖哈希无碰撞。
  bool sameValues(_Overlay other) {
    final changes = base.differences(other.base);
    if (changes.length > own.length + other.own.length) return false;
    for (final key in changes) {
      if (!$ElGenUtil.typedValueEquals(this[key], other[key])) return false;
    }
    for (final entry in own.entries) {
      if (!$ElGenUtil.typedValueEquals(entry.value, other[entry.key])) return false;
    }
    for (final entry in other.own.entries) {
      if (!$ElGenUtil.typedValueEquals(this[entry.key], entry.value)) return false;
    }
    return true;
  }
}
