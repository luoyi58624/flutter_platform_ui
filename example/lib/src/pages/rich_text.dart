import 'package:base_ui/base_ui.dart';

import 'example_page.dart';

/// 用一则骑行通知演示嵌套文字、行内组件和局部点击。
class RichTextPage extends StatefulWidget {
  const RichTextPage({super.key});

  @override
  State<RichTextPage> createState() => _RichTextPageState();
}

class _RichTextPageState extends State<RichTextPage> {
  static const _label = Style(fontSize: 13, fontWeight: .w600, color: Color(0xff65738b));
  static const _body = Style(fontSize: 17, lineHeight: 1.8);
  static const _blue = Color(0xff245bca);
  bool _expanded = false;

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '富文本',
    child: Scroll.single(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Center(
        child: SizedBox(
          width: 600,
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 12,
            children: [
              const Text('嵌套样式 · 拖动或长按选中', style: _label),
              // 地点整体加粗，内层的「北门」只改颜色，仍和前后文字共用一个段落。
              const DocsSelection(
                child: Text([
                  '本周六在',
                  Text(['东湖绿道', Text('北门', style: Style(color: _blue))], style: Style(fontWeight: .bold)),
                  '集合。出发时间由 ',
                  Text(
                    '08:00',
                    style: Style(color: Color(0xff8792a6), textDecorationLine: .lineThrough),
                  ),
                  ' 调整为 ',
                  Text(
                    '08:30',
                    style: Style(fontWeight: .bold, textBackgroundColor: Color(0xffffedb4)),
                  ),
                  '，请提前十分钟到达。',
                ], style: _body),
              ),
              const SizedBox(height: 12),
              const Text('行内组件', style: _label),
              const Text([
                Div(
                  style: Style(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    borderRadius: BorderRadius.all(Radius.circular(6)),
                    bgColor: Color(0xffdcf6ec),
                    color: Color(0xff08735a),
                    fontSize: 13,
                    fontWeight: .w600,
                  ),
                  child: '报名中',
                ),
                '  周末骑行还剩 ',
                Text(
                  6,
                  style: Style(fontSize: 22, fontWeight: .bold, color: Color(0xff08735a)),
                ),
                ' 个名额。',
              ], style: _body),
              const SizedBox(height: 12),
              const Text('行内点击', style: _label),
              _route(),
            ],
          ),
        ),
      ),
    ),
  );

  /// 只有链接接收点击，展开后的路线仍在原段落中换行。
  Widget _route() {
    final label = _expanded ? '收起路线' : '查看路线';
    void toggle(TapEventDetails _) => setState(() => _expanded = !_expanded);

    return Text([
      '全程约 18 公里，沿途设有两个补给点。 ',
      Text(
        label,
        style: const Style(
          color: _blue,
          cursor: SystemMouseCursors.click,
          textDecorationLine: .underline,
          onHover: Style(color: Color(0xff163d96)),
          onFocusVisible: Style(bgColor: Color(0xffedf3ff)),
        ),
        event: Button.wrapEvent(onTap: toggle),
        semantics: Button.wrapSemantics(label: label, onTap: toggle),
      ),
      if (_expanded) ...[
        '\n北门 → ',
        const Text('湖心亭', style: Style(fontWeight: .bold)),
        ' → ',
        const Text('杉林驿站', style: Style(fontWeight: .bold)),
        ' → 北门',
      ],
    ], style: _body);
  }
}
