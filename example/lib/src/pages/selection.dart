import 'dart:convert' show LineSplitter;
import 'dart:math' show max;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'example_page.dart';

/// 让多个独立文本节点共享一个选区，标题栏只监听选中内容，不参与选择。
class SelectionPage extends StatefulWidget {
  const SelectionPage({super.key, this.virtual = false});

  /// 默认全文挂载；虚拟模式只构建视口和缓存区域内的段落。
  final bool virtual;

  /// 两个入口共用资源包缓存的解析结果。每行是一段，兼容 LF 和 CRLF。
  static Future<List<String>> loadArticle() =>
      rootBundle.loadStructuredData('assets/slow_train.txt', (text) async => const LineSplitter().convert(text));

  @override
  State<SelectionPage> createState() => _SelectionPageState();
}

class _SelectionPageState extends State<SelectionPage> {
  final _article = SelectionPage.loadArticle();
  final _selection = SelectionController();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: widget.virtual ? '虚拟滚动选中' : '长文本选中',
    trailing: ListenableBuilder(
      listenable: _selection,
      builder: (_, _) {
        final text = _selection.text;
        return Div(
          style: const Style(fontSize: 13, color: Color(0xff65738b)),
          child: text == null ? '拖动或长按选中' : '已选 ${text.length} 个字符',
        );
      },
    ),
    child: FutureBuilder(
      future: _article,
      builder: (context, snapshot) {
        final paragraphs = snapshot.data;
        if (paragraphs == null) {
          return Center(child: Text(snapshot.hasError ? '文章加载失败' : '正在加载文章…'));
        }
        final article = DocsSelection(
          controller: _selection,
          child: LayoutBuilder(
            builder: (_, constraints) {
              // 只限制正文的行宽，滚动条和两侧空白的滚轮命中仍覆盖整个视口。
              final padding = EdgeInsets.symmetric(horizontal: max(24, (constraints.maxWidth - 672) / 2), vertical: 36);
              if (!widget.virtual) {
                return Scroll(
                  builder: (context, viewport) => Padding(padding: padding, child: viewport),
                  spacing: 20,
                  children: <Widget>[for (final (index, text) in paragraphs.indexed) _paragraph(index, text)],
                );
              }
              return Scroll(
                children: [
                  VirtualPadding(
                    padding: padding,
                    child: VirtualList.builder(
                      itemCount: paragraphs.length,
                      spacing: 20,
                      itemBuilder: (_, index) => _paragraph(index, paragraphs[index]),
                    ),
                  ),
                ],
              );
            },
          ),
        );
        if (!widget.virtual) return article;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Div(
              style: Style(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                bgColor: Color(0xffedf3ff),
                color: Color(0xff354d78),
                fontSize: 13,
                lineHeight: 1.5,
                textAlign: TextAlign.center,
              ),
              child: '全选只会选中当前可见的段落。继续滚动时，新出现的段落也会被选中。',
            ),
            Expanded(child: article),
          ],
        );
      },
    ),
  );

  /// 每行原文都是独立的选区节点；选择多段时由选区还原换行。
  Widget _paragraph(int index, String text) {
    if (index == 0) {
      return Div(
        style: const Style(fontSize: 26, fontWeight: .w700),
        child: text,
      );
    }
    // 这份手记里独占一行的短句是各月的小标题。
    return Text(
      text,
      style: text.length < 24
          ? const Style(fontSize: 21, fontWeight: .w700)
          : const Style(fontSize: 16, lineHeight: 1.85, color: Color(0xff35435a)),
    );
  }
}
