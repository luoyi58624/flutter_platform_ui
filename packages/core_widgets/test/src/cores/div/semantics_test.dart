import 'package:core_widgets/core_widgets.dart' show Semantics;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('配置等值', _registerEqualityTests);
}

void _noop() {}

/// Semantics 等值口径：便利构造逐字段结构比较（挡住 build 内联新实例击穿
/// render 侧 `set semantics` 等值门），显式 properties 维持 identity 比较。
void _registerEqualityTests() {
  group('便利构造：结构等值', () {
    test('同参数两实例 == 且 hashCode 相等', () {
      final a = Semantics(label: 'ok', button: true);
      final b = Semantics(label: 'ok', button: true);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('参数不同则 !=', () {
      expect(Semantics(label: 'a'), isNot(equals(Semantics(label: 'b'))));
      expect(Semantics(button: true), isNot(equals(Semantics(link: true))));
    });

    test('回调按函数 == 比较：同一 tearoff 相等，内联新闭包不等', () {
      final a = Semantics(label: 'x', onTap: _noop);
      final b = Semantics(label: 'x', onTap: _noop);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final c = Semantics(label: 'x', onTap: () {});
      final d = Semantics(label: 'x', onTap: () {});
      expect(c, isNot(equals(d)));
    });

    test('语义树策略字段仍参与比较', () {
      expect(Semantics(label: 'x', container: true), isNot(equals(Semantics(label: 'x'))));
    });
  });

  group('显式 properties：identity 语义保留', () {
    test('同一 properties 实例 ==', () {
      const props = SemanticsProperties(label: 'p');
      final a = Semantics(properties: props);
      final b = Semantics(properties: props);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('内容相同的两个显式实例仍 !=（不做全字段结构比较）', () {
      final a = Semantics(properties: const SemanticsProperties(label: 'p'));
      // ignore: prefer_const_constructors
      final b = Semantics(properties: SemanticsProperties(label: 'p'));
      expect(a, isNot(equals(b)));
    });

    test('便利构造与显式构造（非同一实例）!=', () {
      final a = Semantics(label: 'p');
      // ignore: prefer_const_constructors
      final b = Semantics(properties: SemanticsProperties(label: 'p'));
      expect(a, isNot(equals(b)));
    });
  });
}
