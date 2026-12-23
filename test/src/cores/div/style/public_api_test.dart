import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/base_ui.dart'
    show
        ElDimension,
        ElInheritedBox,
        ElInheritedText,
        ElInheritedVars,
        ElLengthKind,
        ElRenderView,
        ElResolvedBox,
        ElResolvedStyle,
        ElStyle,
        ElView;

/// 只经公开入口访问的样式能力。

void main() {
  const red = Color(0xffff0000);

  test('普通列表按内容比较，变量集合沿用自身相等规则', () {
    final items = [1, 2];
    final first = ElStyle(
      fontFamilyFallback: ['a', 'b'],
      vars: {'nested': items},
      onHover: const ElStyle(color: red),
    );
    final second = ElStyle(
      fontFamilyFallback: ['a', 'b'],
      vars: {'nested': items},
      onHover: const ElStyle(color: red),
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
    expect(
      const ElInheritedText(fontFamilyFallback: ['a', 'b']),
      const ElInheritedText(fontFamilyFallback: ['a', 'b']),
    );
    expect(const ElInheritedBox(iconSize: 24), const ElInheritedBox(iconSize: 24));
    expect(const ElResolvedBox(width: ElDimension.pixels(10)), const ElResolvedBox(width: ElDimension.pixels(10)));
  });

  test('只导入 ElStyle 即可复制、清空字段和递归合并', () {
    const original = ElStyle(
      color: red,
      onHover: ElStyle(color: red, opacity: .5),
      vars: {'a': 1},
    );
    const replacement = ElStyle(bgColor: red);
    final copy = original.copyWith(color: null, onHover: replacement, vars: const {'b': 2});
    expect(copy.color, isNull);
    expect(copy.onHover, same(replacement));
    expect(copy.vars, {'b': 2});

    final merged = original.merge(const ElStyle(onHover: replacement, vars: {'b': 2}));
    expect(merged.onHover?.color, red);
    expect(merged.onHover?.bgColor, red);
    expect(merged.onHover?.opacity, .5);
    expect(merged.vars, {'a': 1, 'b': 2});
  });

  group('ElStyle.hasFocusStyle', () {
    test('未声明焦点变体时为 false', () {
      expect(ElStyle.hasFocusStyle(null), isFalse);
      expect(ElStyle.hasFocusStyle(const ElStyle(color: red)), isFalse);
      expect(ElStyle.hasFocusStyle(const ElStyle(onHover: ElStyle(color: red))), isFalse);
    });

    test('声明 onFocus 或 onFocusVisible 时为 true', () {
      expect(ElStyle.hasFocusStyle(const ElStyle(onFocus: ElStyle(color: red))), isTrue);
      expect(ElStyle.hasFocusStyle(const ElStyle(onFocusVisible: ElStyle(color: red))), isTrue);
    });

    test('嵌套在其他变体里的焦点变体同样识别', () {
      expect(
        ElStyle.hasFocusStyle(
          const ElStyle(
            onHover: ElStyle(onFocus: ElStyle(color: red)),
          ),
        ),
        isTrue,
      );
    });
  });

  group('ElStyle.resolveLength', () {
    test('数字按像素、百分比按可用长度换算', () {
      expect(ElStyle.resolveLength(12, 300), 12);
      expect(ElStyle.resolveLength('50%', 300), 150);
    });

    test('空值、auto 与无效字符串返回 null', () {
      expect(ElStyle.resolveLength(null, 300), isNull);
      expect(ElStyle.resolveLength('auto', 300), isNull);
      expect(ElStyle.resolveLength('abc', 300), isNull);
    });
  });

  group('ElStyle.toTextStyle', () {
    test('空样式得到全空的文字样式', () {
      final style = ElStyle.toTextStyle(null);
      expect(style.color, isNull);
      expect(style.fontSize, isNull);
      expect(style.fontWeight, isNull);
    });

    test('映射自身声明的文字字段', () {
      final style = ElStyle.toTextStyle(const ElStyle(color: red, fontSize: 20, fontWeight: FontWeight.w700));
      expect(style.color, red);
      expect(style.fontSize, 20);
      expect(style.fontWeight, FontWeight.w700);
    });
  });

  testWidgets('经 ElRenderView 读取解析后的样式', (tester) async {
    const blue = Color(0xff0000ff);
    const green = Color(0xff00ff00);
    const token = #publicApiToken;
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            height: 100,
            child: Align(
              alignment: Alignment.topLeft,
              child: ElView(
                style: ElStyle(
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

    final render = tester.renderObject<ElRenderView>(find.byType(ElView));
    final ElResolvedStyle resolved = render.committedResolvedStyle;
    final ElResolvedBox box = resolved.box;
    final ElInheritedText text = resolved.inheritedText;
    final ElInheritedBox inheritedBox = resolved.inheritedBox;
    final ElInheritedVars vars = resolved.inheritedVars;
    final ElDimension width = box.width!;

    expect(box.bgColor, red);
    expect(width.kind, ElLengthKind.percent);
    expect(width.resolve(200), 100);
    expect(text.color, blue);
    expect(inheritedBox.iconColor, green);
    expect(vars.map[token], 1);
    expect(render.resolvedPadding, const EdgeInsets.all(4));
  });
}
