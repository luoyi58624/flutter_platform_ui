import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' show TextStyle;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

/// 只经公开入口访问的样式能力。

void main() {
  const red = Color(0xffff0000);

  test('手写快照用普通 Map，复制保留引用，显式替换不合并，空表清除', () {
    const parent = ResolvedStyle(vars: {#gap: 8, #size: 16});
    final copy = parent.copyWith(textAlign: TextAlign.center);
    expect(copy.vars, same(parent.vars));
    final changed = copy.copyWith(vars: {#size: 20});
    expect(changed.vars, {#size: 20});
    expect(changed.copyWith(vars: const <Object, Object>{}).vars, isEmpty);
    expect(parent.vars[#size], 16);
    expect(() => changed.vars[#size] = 12, throwsUnsupportedError);
    expect(() => parent.copyWith(vars: null), throwsA(isA<TypeError>()));
  });

  test('变量表按值类型判等，顺序不影响快照哈希，集合值不做递归比较', () {
    final items = [1];
    final first = ResolvedStyle(vars: {#gap: 8, #data: items});
    final reordered = ResolvedStyle(vars: {#data: items, #gap: 8});
    final changed = ResolvedStyle(vars: {#gap: 8.0, #data: items});
    expect(first, reordered);
    expect(first.hashCode, reordered.hashCode);
    expect(first.inheritedValuesDiffer(reordered), isFalse);
    expect(first, isNot(changed));
    expect(first.inheritedValuesDiffer(changed), isTrue);
    final otherItems = [1];
    expect(first, isNot(ResolvedStyle(vars: {#gap: 8, #data: otherItems})));
  });

  test('独立引擎继承手写变量，命中变体按键覆盖，结果只读且可以再次用作声明', () {
    const parent = ResolvedStyle(vars: {#gap: 8, #size: 16});
    final result = StyleEngin.resolveWith(
      const .new(onSelected: .new(vars: {#gap: 12})),
      brightness: .light,
      breakpointWidth: 800,
      parent: parent,
      selected: true,
    );
    expect(result.vars, {#gap: 12, #size: 16});
    expect(parent.vars[#gap], 8);
    expect(() => result.vars.clear(), throwsUnsupportedError);
    final next = StyleEngin.resolveWith(.new(vars: result.vars), brightness: .light, breakpointWidth: 800);
    expect(next.vars, same(result.vars));
  });

  test('普通列表按内容比较，变量集合沿用自身相等规则', () {
    final items = [1, 2];
    final first = Style(
      fontFamilyFallback: ['a', 'b'],
      vars: {'nested': items},
      onHover: const Style(color: red),
    );
    final second = Style(
      fontFamilyFallback: ['a', 'b'],
      vars: {'nested': items},
      onHover: const Style(color: red),
    );
    expect(first, second);
    expect(first.hashCode, second.hashCode);
    expect({first, second}, hasLength(1));
    final changed = first.copyWith(
      vars: {
        'nested': [1.0, 2.0],
      },
    );
    expect(changed, isNot(first));
    expect(first.copyWith(fontFamilyFallback: ['b', 'a']), isNot(first));
    expect(const TextStyle(fontFamilyFallback: ['a', 'b']), const TextStyle(fontFamilyFallback: ['a', 'b']));
    expect(const InheritedBox(iconSize: 24), const InheritedBox(iconSize: 24));
    expect(const ResolvedBox(width: Dimension.pixels(10)), const ResolvedBox(width: Dimension.pixels(10)));
  });

  test('只导入 Style 即可复制、清空字段和递归合并', () {
    const original = Style(
      color: red,
      onHover: Style(color: red, opacity: .5),
      vars: {'a': 1},
    );
    const replacement = Style(bgColor: red);
    final copy = original.copyWith(color: null, onHover: replacement, vars: const {'b': 2});
    expect(copy.color, isNull);
    expect(copy.onHover, same(replacement));
    expect(copy.vars, {'b': 2});

    final merged = original.merge(const Style(onHover: replacement, vars: {'b': 2}));
    expect(merged.onHover?.color, red);
    expect(merged.onHover?.bgColor, red);
    expect(merged.onHover?.opacity, .5);
    expect(merged.vars, {'a': 1, 'b': 2});
  });

  group('Style.hasFocusStyle', () {
    test('未声明焦点变体时为 false', () {
      expect(Style.hasFocusStyle(null), isFalse);
      expect(Style.hasFocusStyle(const Style(color: red)), isFalse);
      expect(Style.hasFocusStyle(const Style(onHover: Style(color: red))), isFalse);
    });

    test('声明 onFocus 或 onFocusVisible 时为 true', () {
      expect(Style.hasFocusStyle(const Style(onFocus: Style(color: red))), isTrue);
      expect(Style.hasFocusStyle(const Style(onFocusVisible: Style(color: red))), isTrue);
    });

    test('嵌套在其他变体里的焦点变体同样识别', () {
      expect(
        Style.hasFocusStyle(
          const Style(
            onHover: Style(onFocus: Style(color: red)),
          ),
        ),
        isTrue,
      );
    });
  });

  group('Style.resolveLength', () {
    test('数字按像素、百分比按可用长度换算', () {
      expect(Style.resolveLength(12, 300), 12);
      expect(Style.resolveLength('50%', 300), 150);
    });

    test('空值、auto 与无效字符串返回 null', () {
      expect(Style.resolveLength(null, 300), isNull);
      expect(Style.resolveLength('auto', 300), isNull);
      expect(Style.resolveLength('abc', 300), isNull);
    });
  });

  group('Style.toTextStyle', () {
    test('空样式得到全空的文字样式', () {
      final style = Style.toTextStyle(null);
      expect(style.color, isNull);
      expect(style.fontSize, isNull);
      expect(style.fontWeight, isNull);
    });

    test('映射自身声明的文字字段', () {
      final style = Style.toTextStyle(const Style(color: red, fontSize: 20, fontWeight: FontWeight.w700));
      expect(style.color, red);
      expect(style.fontSize, 20);
      expect(style.fontWeight, FontWeight.w700);
    });
  });

  testWidgets('经 RenderDiv 读取解析后的样式', (tester) async {
    const blue = Color(0xff0000ff);
    const green = Color(0xff00ff00);
    const token = #publicApiToken;
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: TestFrame(
          alignment: Alignment.topLeft,
          child: TestBox(
            width: 200,
            height: 100,
            child: TestFrame(
              alignment: Alignment.topLeft,
              child: Div(
                style: Style(
                  width: '50%',
                  height: 10,
                  padding: EdgeInsets.all(4),
                  bgColor: red,
                  color: blue,
                  iconColor: green,
                  vars: {token: 1},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final render = tester.renderObject<RenderDiv>(find.byType(Div));
    final ResolvedStyle resolved = render.committedResolvedStyle;
    final ResolvedBox box = resolved.box;
    final TextStyle text = resolved.textStyle;
    final InheritedBox inheritedBox = resolved.inheritedBox;
    final Map<Object, Object> vars = resolved.vars;
    final Dimension width = box.width!;

    expect(box.bgColor, red);
    expect(width.kind, LengthKind.percent);
    expect(width.resolve(200), 100);
    expect(text.color, blue);
    expect(inheritedBox.iconColor, green);
    expect(vars[token], 1);
    expect(render.resolvedPadding, const EdgeInsets.all(4));
  });
}
