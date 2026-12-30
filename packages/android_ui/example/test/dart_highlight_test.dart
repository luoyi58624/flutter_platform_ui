import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/src/widgets/dart_highlight.dart';

void main() {
  List<TextSpan> highlight(String source, {bool dark = false}) {
    final spans = DartHighlight.spans(source, dark: dark);
    expect(TextSpan(children: spans).toPlainText(), source);
    expect(spans.every((span) => span.children == null && span.text!.isNotEmpty), isTrue);
    return spans;
  }

  Color color(List<TextSpan> spans, String token) => spans.singleWhere((span) => span.text == token).style!.color!;

  test('首尾空白、制表符、BOM 和换行原样保留，行注释与嵌套块注释不干扰后续词法', () {
    const line = '/// 中文 / 😀 “引号” /* const';
    const block = '/* a /* inner */\r\n// ignored " */';
    final spans = highlight('\ufeff\t$line\r\n$block\rfinal _Preview2  \n');
    expect(color(spans, line), color(spans, block));
    expect(color(spans, 'final'), isNot(color(spans, line)));
    expect(color(spans, '_Preview2'), isNot(color(spans, 'final')));
    expect(highlight(''), isEmpty);
    expect(highlight('  \n\t\r\n').single.style, isNull);
  });

  test('转义、原始和三引号字符串中的注释符、插值符不截断源码', () {
    const values = [
      r'''"don't // \" \${final}"''',
      r"""'it\'s /* false */'""",
      r'''r"^(\d+)//\${name}\"''',
      r"""r'${true} /* raw */'""",
      '"""中文\n// 另一行 "引号"\n"""',
      "r'''\${hidden}\n/* ignore */'''",
    ];
    final spans = highlight('final text = [${values.join(', ')}];');
    final strings = color(spans, values.first);
    for (final value in values) {
      expect(color(spans, value), strings);
    }
    expect(color(spans, 'final'), isNot(strings));
  });

  test('表格同引号插值表达式内可继续使用字符串、嵌套括号、注释和数字', () {
    const source = r"""Div(child: '${cell.row['role']} · ${read({'id': 42 /* } */})} 人');""";
    final spans = highlight(source);
    final string = color(spans, "'role'");
    expect(color(spans, "'id'"), string);
    expect(color(spans, r'} · ${'), string);
    expect(color(spans, "} 人'"), string);
    expect(color(spans, '42'), isNot(string));
    expect(color(spans, '/* } */'), isNot(string));
  });

  test('导入和形参中的上下文关键字与画廊的同名方法、枚举值和属性区分', () {
    const source =
        "import 'dart:ui' show Color; build({required bool ok}) => "
        "AndroidMessage.show(Div.of(context), variant: .base, required: ok);";
    final spans = highlight(source);
    final keyword = color(spans, 'import');
    final words = spans.where((span) => span.style?.color == keyword).map((span) => span.text);
    expect(words, ['import', 'show', 'required']);
  });

  for (final dark in [false, true]) {
    test('${dark ? "暗" : "亮"}色：类名、关键字与数字可辨，只改前景色且对比度达标', () {
      const values = ['true', 'false', 'null', '.66', '1.25e-3', '2E+6', '1_000', '0xff12_ab34'];
      final spans = highlight("const AndroidButton(text: '确认', values: [${values.join(', ')}]); // 说明", dark: dark);
      final literal = color(spans, values.first);
      for (final number in values) {
        expect(color(spans, number), literal);
      }
      final colors = <Color>{};
      final bg = (dark ? const Color(0xff191920) : const Color(0xfff6f6fb)).computeLuminance();
      for (final span in spans) {
        final style = span.style;
        if (style == null) continue;
        expect(style, Style.toTextStyle(.new(color: style.color)));
        final fg = style.color!.computeLuminance();
        final ratio = (fg + .05) / (bg + .05);
        expect(dark ? ratio : 1 / ratio, greaterThanOrEqualTo(4.5));
        colors.add(style.color!);
      }
      expect(colors, hasLength(5));
    });
  }

  test('长文本与未完片段不回退或丢失字符，连续正文不拆成单字符', () {
    expect(highlight('widget.build(context);  ' * 500), hasLength(1));
    expect(highlight('/*' * 5000), hasLength(1));
    expect(highlight("'''\n${'abc\n' * 2500}"), hasLength(1));
    highlight(r"""'${""" * 3000);
  });
}
