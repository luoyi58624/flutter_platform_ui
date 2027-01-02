import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 对照正文与六级标题的默认样式，展示段落、行内修饰和富文本混排。
class TextPage extends StatelessWidget {
  const TextPage({super.key});

  static const _label = Style(fontSize: 13, fontWeight: .w600, color: .new(0xff526681));
  static const _blue = Style(color: .new(0xff245bca));

  @override
  Widget build(BuildContext context) => SelectionArea(
    child: ExamplePage(
      title: '文本',
      child: Center(
        child: SizedBox(
          width: 640,
          child: Scroll(
            padding: const .all(24),
            spacing: 16,
            children: [
              for (final (name, sample) in const <(String, Text)>[
                ('Text', Text('普通正文，继承上层的文字样式。')),
                ('H1', H1('一级标题')),
                ('H2', H2('二级标题')),
                ('H3', H3('三级标题')),
                ('H4', H4('四级标题')),
                ('H5', H5('五级标题')),
                ('H6', H6('六级标题')),
              ])
                Row(
                  children: [
                    SizedBox(width: 56, child: Text(name, style: _label)),
                    Expanded(child: sample),
                  ],
                ),
              const Div(style: .new(height: 1, bgColor: .new(0xffe6eaf1))),
              const Text('富文本混排', style: _label),
              const Text([
                'Text  ',
                H1('H1'),
                '  ',
                H2('H2'),
                '  ',
                H3('H3'),
                '  ',
                H4('H4'),
                '  ',
                H5('H5'),
                '  ',
                H6('H6'),
              ]),
              const Div(
                style: .new(padding: .all(20), borderRadius: .all(.circular(14)), bgColor: .new(0xfff2f6fd)),
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: 12,
                  children: [
                    H2(['沿着', Text('海岸线', style: _blue), '出发', H6('  /  第 1 站', style: .new(color: .new(0xff526681)))]),
                    Text([
                      '周六早上 ',
                      H4('06:30', style: _blue),
                      ' 在',
                      Mark(B('白塔码头')),
                      '集合。沿木栈道向东走 ',
                      H5('800 米'),
                      '，就能看见海边的第一座灯塔。',
                    ], style: .new(lineHeight: 1.7)),
                    Small(['出发时间已从 ', Del('07:00'), ' 调整为 ', Ins('06:30'), '。']),
                  ],
                ),
              ),
              const Text('段落与行内修饰', style: _label),
              const P([B('粗体'), ' · ', I('Italic'), ' · ', U('下划线'), ' · ', Mark('高亮'), ' · ', Small('小号文字')]),
              const P(['水的化学式是 H', Sub('2'), 'O，圆的面积是 πr', Sup('2'), '。']),
              const P(['按 ', Kbd('Ctrl'), ' + ', Kbd('C'), ' 复制代码 ', Code("print('Hello')"), '。']),
            ],
          ),
        ),
      ),
    ),
  );
}
