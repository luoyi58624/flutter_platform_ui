import 'dart:math';

import 'package:core_widgets/widgets.dart' show InheritedVars;
import 'package:el_annotation/el_annotation.dart' show $ElGenUtil, ElMergeModel;
import 'package:flutter_test/flutter_test.dart';

/// 同类型值逐字段合并，不能把本地声明一概当成完整覆盖。
class _Pair implements ElMergeModel<_Pair> {
  _Pair({this.x, this.y});

  final int? x;
  final int? y;

  @override
  _Pair merge(_Pair? other) => _Pair(x: other?.x ?? x, y: other?.y ?? y);
}

void main() {
  Map<Object, Object> wide() => {for (var i = 0; i < 160; i++) i: i};

  test('单键局部声明与多键合并交替，父表和兄弟保持独立，新增与覆盖保持原顺序', () {
    for (final width in [8, 9, 13, 30, 50]) {
      final theme = <Object, Object>{for (var i = 0; i < width; i++) i: i};
      final parent = InheritedVars.empty.merge(theme);
      expect(parent.map, same(theme));
      expect(parent.merge({0: 0}), same(parent));
      final row = parent.merge({#local: 1});
      final sibling = parent.merge({#local: 2});
      final child = row.merge({0: 0.0}).merge({1: -1, #extra: 3});
      final expected = <Object, Object>{...theme, #local: 1, 0: 0.0, 1: -1, #extra: 3};
      expect(child, InheritedVars(expected));
      expect(child.map.keys, orderedEquals(expected.keys));
      expect(child.map[0], isA<double>());
      expect(row.map[0], isA<int>());
      expect(row.map[#local], 1);
      expect(sibling.map[#local], 2);
      expect(parent.map.containsKey(#local), isFalse);
    }
  });

  test('两边各覆盖八键能抵消十六个差异，第十七个差异不能被吞掉', () {
    final base = InheritedVars(wide());
    final a = base.merge({for (var i = 0; i < 8; i++) i: -1});
    for (final n in [16, 17, 16]) {
      final other = InheritedVars({...wide(), for (var i = 0; i < n; i++) i: -1});
      final b = other.merge({for (var i = 8; i < 16; i++) i: i});
      expect(a == b, n == 16);
      expect(b == a, n == 16);
      expect(b.stabilize(a), same(n == 16 ? a : b));
      final sibling = other.merge({for (var i = 8; i < 16; i++) i: i.toDouble()});
      expect(a, isNot(sibling));
      expect(b, isNot(sibling));
    }
  });

  test('基表增删键后覆盖可以恢复等值，未被覆盖的新增、缺失和类型变化仍可见', () {
    final parent = InheritedVars(wide());
    final changed = InheritedVars(
      wide()
        ..remove(159)
        ..[200] = 200,
    );
    final a = parent.merge({200: 200});
    final b = changed.merge({159: 159});
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(changed.merge({159: 159.0})));
    expect(a, isNot(changed.merge({201: 201})));
    expect(a, isNot(parent.merge({201: 201})));
    expect(a, b);
  });

  test('随机兄弟覆盖交错比较，与逐键全量对照一致', () {
    final random = Random(17);
    final parents = List.generate(6, (i) => InheritedVars({...wide(), i: i.toDouble()}));
    for (var i = 0; i < 240; i++) {
      final x = random.nextInt(parents.length);
      final y = random.nextInt(parents.length);
      final first = parents[x].merge({x: x, 200: i});
      final second = parents[y].merge({y: i.isEven ? y : y.toDouble(), 200: i});
      for (final candidate in [
        second,
        parents[y],
        first.merge({200: i.toDouble()}),
      ]) {
        final expected = $ElGenUtil.typedMapEquals(first.map, candidate.map);
        expect(first == candidate, expected);
        expect(candidate == first, expected);
      }
    }
  });

  test('宽表连续多层小覆盖，每层与旧版整表合并的值、顺序和哈希一致', () {
    final random = Random(0x7121);
    var expected = wide();
    var actual = InheritedVars(expected);
    final snapshots = <(InheritedVars, Map<Object, Object>)>[];
    for (var depth = 0; depth < 48; depth++) {
      // 每层保证有新键，其余键混合覆盖祖先和更早的局部声明。
      final local = <Object, Object>{160 + depth: depth};
      while (local.length < 1 + depth % 8) {
        final key = random.nextInt(160 + depth);
        local[key] = random.nextBool() ? key.toDouble() : -depth;
      }
      expected = $ElGenUtil.mergeMapValues(expected, local, ElMergeModel.mergeValue);
      actual = actual.merge(local);
      snapshots.add((actual, expected));
    }

    // 最后再逐层读取，防止后续合并或压平修改先前的快照。
    for (final (vars, reference) in snapshots) {
      final map = vars.map;
      expect(map.length, reference.length);
      expect(map.keys, orderedEquals(reference.keys));
      expect(map.values, orderedEquals(reference.values));
      expect($ElGenUtil.typedMapEquals(reference, map), isTrue);
      expect(map.containsKey(-1), isFalse);
      expect(map[-1], isNull);
      final reversed = InheritedVars(Map.fromEntries(reference.entries.toList().reversed));
      expect(vars, reversed);
      expect(vars.hashCode, reversed.hashCode);
      expect(vars.stabilize(reversed), same(reversed));
    }
  });

  test('同值复用、等值数字变型、集合键及集合值保持原有语义', () {
    final key = [1];
    final items = [2];
    final parent = InheritedVars({...wide(), key: items});
    expect(parent.merge({key: items, 159: 159}), same(parent));
    final child = parent.merge({159.0: 159.0});
    expect(child, isNot(parent));
    expect(child.map[159], isA<double>());
    expect(child.map.keys.elementAt(159), isA<int>());
    expect(child.map[key], same(items));
    expect(child.map[[1]], isNull);
    final other = [2];
    final next = child.merge({key: other});
    expect(next, isNot(child));
    expect(next.map[key], same(other));
    expect(parent.map[key], same(items));
  });

  test('多层模型读取父字段，切换为异类值后不复用旧字段', () {
    final parent = InheritedVars({...wide(), #p: _Pair(x: 1, y: 2)});
    final child = parent.merge({#p: _Pair(x: 3)});
    final leaf = child.merge({#p: _Pair(y: 4)});
    final pair = leaf.map[#p] as _Pair;
    expect((pair.x, pair.y), (3, 4));
    final replaced = leaf.merge({#p: 0}).merge({#p: _Pair(y: 5)});
    expect((replaced.map[#p] as _Pair).x, isNull);
    expect((child.map[#p] as _Pair).y, 2);
  });

  test('特殊键比较器按原父表查值，真正合并后与普通 Map.of 的键语义一致', () {
    final a = _Key(1);
    final b = _Key(1);
    final base = Map<Object, Object>.identity()
      ..addAll(wide())
      ..[a] = 1
      ..[b] = 2;
    final child = InheritedVars(base).merge({#newKey: 3});
    final reference = Map<Object, Object>.of(base)..[#newKey] = 3;
    expect(child.map.length, reference.length);
    expect(child.map.keys, orderedEquals(reference.keys));
    expect(child.map[_Key(1)], 2);
    expect(base[a], 1);

    // 两个相等但非同一的局部键都必须基于原父值合并，不能串行叠加。
    final parent = InheritedVars({...wide(), a: _Pair(x: 1, y: 2)});
    final local = Map<Object, Object>.identity()
      ..[a] = _Pair(x: 3)
      ..[b] = _Pair(y: 4);
    final merged = parent.merge(local).map[_Key(1)] as _Pair;
    expect((merged.x, merged.y), (1, 4));
  });
}

class _Key {
  _Key(this.id);

  final int id;

  @override
  bool operator ==(Object other) => other is _Key && other.id == id;

  @override
  int get hashCode => id;
}
