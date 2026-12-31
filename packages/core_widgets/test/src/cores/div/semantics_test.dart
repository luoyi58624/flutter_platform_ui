import 'dart:ui' show SemanticsRole, TextDirection;

import 'package:core_widgets/cores.dart' show Div, Semantics;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter_test/flutter_test.dart';

import 'semantics/annotation.dart' as annotation;

void main() {
  group('annotation', annotation.main);

  test('const Div 可内联语义声明，便利属性与回调按实例复用', () {
    const div = Div(
      semantics: Semantics(label: '提交', button: true, onTap: _noop),
      child: '提交',
    );
    const declaration = Semantics(label: '提交', button: true, onTap: _noop);
    expect(div.semantics, same(declaration));

    final props = declaration.properties;
    expect(declaration.properties, same(props));
    expect(props.label, '提交');
    expect(props.button, isTrue);
    expect(props.onTap, _noop);
  });

  test('const 声明保留显式 properties 和语义边界', () {
    const props = SemanticsProperties(tooltip: '提示');
    const declaration = Semantics(container: true, explicitChildNodes: true, properties: props);
    expect(declaration.properties, same(props));
    expect(declaration.container, isTrue);
    expect(declaration.explicitChildNodes, isTrue);
  });

  test('构造时仍校验参数互斥和链接约束，不必先读取 properties', () {
    const props = SemanticsProperties(label: '完整');
    expect(() => Semantics(properties: props, label: '简写'), throwsAssertionError);
    expect(() => Semantics(linkUrl: Uri.parse('https://example.org')), throwsAssertionError);
  });

  group('配置等值', _registerEqualityTests);
}

void _noop() {}

/// Semantics 等值口径：便利构造逐字段结构比较（挡住 build 内联新实例击穿
/// render 侧 `set semantics` 等值门），显式 properties 维持 identity 比较。
void _registerEqualityTests() {
  group('便利构造：结构等值', () {
    test('常量与运行时声明按字段等值，读取属性前后哈希一致', () {
      const a = Semantics(label: '标签', role: .tab, selected: true, textDirection: .rtl);
      final b = Semantics(label: '标签', role: .tab, selected: true, textDirection: .rtl);
      final hash = b.hashCode;
      expect(b, isNot(same(a)));
      expect(b, a);
      expect(a.hashCode, hash);
      expect(b.properties.role, SemanticsRole.tab);
      expect(b.properties.selected, isTrue);
      expect(b.properties.textDirection, TextDirection.rtl);
      expect(b.properties, isNot(same(a.properties)));
      expect(b, a);
      expect(b.hashCode, hash);
    });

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
    test('显式复用便利声明的 properties 时，等值和哈希保持一致', () {
      const a = Semantics(label: '详情', hint: '打开', onLongPress: _noop);
      final b = Semantics(properties: a.properties);
      expect(a, b);
      expect(b, a);
      expect(b.hashCode, a.hashCode);
    });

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
