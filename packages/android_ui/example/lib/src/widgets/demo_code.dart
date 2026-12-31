import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text, DocsSelection;
import 'package:android_ui/android_ui.dart';

import 'dart_highlight.dart';

/// 从正在演示的源文件读取代码。相对导入只限画廊的三份共享辅助文件：
/// 展开公开依赖并在末尾附上实际用到的外壳，使复制结果能独立放进用户的 Android UI 工程。
abstract final class DemoSource {
  /// 展示和复制共享同一个字符串。Windows 的 CRLF 统一为 LF，避免跨行着色留下孤立控制符。
  static Future<String> load(AssetBundle bundle, String path) async {
    Future<String> readFile(String name) async =>
        (await bundle.loadString(name, cache: false)).replaceAll('\r\n', '\n');
    final source = await readFile(path);
    if (!source.contains('widgets/demo_imports.dart')) return source;
    final imports = <String>{};
    final helpers = <String>[];
    final body = <String>[];
    Future<void> read(String file, String text) async {
      final lines = <String>[];
      for (final line in text.split('\n')) {
        if (!line.startsWith("import '")) {
          lines.add(line);
          continue;
        }
        final name = line.split("'")[1];
        if (name.contains(':')) {
          imports.add(line);
        } else if (!name.endsWith('demo_imports.dart')) {
          final dependency = Uri.parse(file).resolve(name).path;
          await read(dependency, await readFile(dependency));
        }
      }
      (file == path ? body : helpers).add(lines.join('\n').trim());
    }

    await read(path, source);
    final common = await readFile('lib/src/widgets/demo_imports.dart');
    for (final line in common.split('\n')) {
      if (line.startsWith('export ')) imports.add(line.replaceFirst('export ', 'import '));
    }
    return "${[imports.join('\n'), ...body, ...helpers].join('\n\n')}\n";
  }
}

/// 初次展开才读取资源，收起时卸载正文。源码只向下展开，加载完成也不移动外层页面。
class DemoCode extends StatefulWidget {
  const DemoCode({super.key, required this.path, required this.title});

  /// 画廊中实际运行的 Dart 文件。
  final String path;

  /// 用于区分同页多个展开按钮的读屏名称。
  final String title;

  @override
  State<DemoCode> createState() => _DemoCodeState();
}

class _DemoCodeState extends State<DemoCode> {
  Future<String>? _source;
  bool _open = false;

  @override
  void didUpdateWidget(DemoCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path != oldWidget.path) {
      _open = false;
      _source = null;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      Div(
        style: .new(alignment: .centerStart),
        child: MergeSemantics(
          child: Div(
            semantics: .new(expanded: _open),
            child: AndroidButton(
              key: ValueKey('code-toggle:${widget.path}'),
              type: .primary,
              variant: .text,
              semanticLabel: '${_open ? '收起' : '查看'}${widget.title}示例代码',
              style: const Style(minHeight: 44, padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
              onTap: (_) => setState(() => _open = !_open),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: .min,
                  spacing: 8,
                  children: [
                    const Icon(Icons.code),
                    Flexible(child: Div(child: _open ? '收起代码' : '查看代码')),
                    Div(
                      style: .new(
                        transform: .rotate(_open ? math.pi : 0),
                        transition: const [.field(.transform, .new(milliseconds: 160), Curves.linear)],
                      ),
                      child: const Icon(Icons.expand_more),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      if (_open)
        FutureBuilder<String>(
          // 在订阅的这一帧才发起读取，即使资源立即报错也不会早于错误处理器。
          future: _source ??= DemoSource.load(DefaultAssetBundle.of(context), widget.path),
          builder: (context, state) {
            if (state.connectionState == ConnectionState.done && state.hasError) {
              return AndroidButton(
                type: .primary,
                variant: .text,
                onTap: (_) => setState(() => _source = null),
                child: '加载失败，重新加载',
              );
            }
            if (state.data case final source?) {
              return _SourcePanel(filename: widget.path.split('/').last, source: source);
            }
            return const Padding(padding: EdgeInsets.all(12), child: Text('正在加载代码…'));
          },
        ),
    ],
  );
}

class _SourcePanel extends StatefulWidget {
  const _SourcePanel({required this.filename, required this.source});
  final String filename;
  final String source;

  @override
  State<_SourcePanel> createState() => _SourcePanelState();
}

class _SourcePanelState extends State<_SourcePanel> {
  Timer? _feedback;
  bool _copied = false;
  bool _wrap = true;

  @override
  void dispose() {
    _feedback?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.source));
    } on PlatformException {
      if (mounted) AndroidMessage.show(context, '无法复制，请选中代码手动复制');
      return;
    } on MissingPluginException {
      if (mounted) AndroidMessage.show(context, '无法复制，请选中代码手动复制');
      return;
    }
    if (!mounted) return;
    _feedback?.cancel();
    setState(() => _copied = true);
    _feedback = Timer(const Duration(seconds: 2), () => setState(() => _copied = false));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    final dark = theme.isDark;
    final hairline = theme.textColor.withValues(alpha: dark ? .22 : .14);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Div(
        style: .new(
          bgColor: dark ? const .new(0xff191920) : const .new(0xfffdfdff),
          border: .all(borderColor: hairline),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        _copied ? '已复制' : widget.filename,
                        style: .new(
                          fontSize: 13,
                          color: _copied ? theme.primary : theme.textColor,
                          direction: .ltr,
                          maxLines: 1,
                          textOverflow: .ellipsis,
                        ),
                      ),
                    ),
                  ),
                  AndroidIconButton(
                    icon: Icons.wrap_text,
                    type: _wrap ? .primary : null,
                    tooltip: _wrap ? '关闭自动换行' : '开启自动换行',
                    onTap: (_) => setState(() => _wrap = !_wrap),
                  ),
                  AndroidIconButton(
                    key: const ValueKey('code-copy'),
                    icon: _copied ? Icons.check : Icons.content_copy,
                    tooltip: _copied ? '已复制' : '复制代码',
                    onTap: (_) => _copy(),
                  ),
                ],
              ),
              const AndroidDivider(),
              Directionality(
                textDirection: .ltr,
                child: Div(
                  style: .new(maxHeight: (MediaQuery.heightOf(context) * .46).clamp(104, 420)),
                  child: _DartBody(source: widget.source, dark: dark, wrap: _wrap),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 使用独立的滚动范围；不要接入画廊的主滚动控制器。
class _DartBody extends StatelessWidget {
  const _DartBody({required this.source, required this.dark, required this.wrap});
  final String source;
  final bool dark;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final text = DocsSelection(
      child: Text.rich(
        TextSpan(children: DartHighlight.spans(source, dark: dark)),
        style: .new(
          color: dark ? const Color(0xffecebf5) : const Color(0xff242333),
          fontSize: 13,
          lineHeight: 1.6,
          softWrap: wrap,
          direction: .ltr,
          userSelect: .text,
        ),
      ),
    );
    return Scroll(
      primary: false,

      children: [
        Padding(
          padding: const .all(12),
          child: wrap ? text : Scroll(primary: false, scrollAxis: .horizontal, children: [text]),
        ),
      ],
    );
  }
}
