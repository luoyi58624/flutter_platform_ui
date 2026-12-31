import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, Positioned, Stack, Text;
import 'package:core_widgets/style.dart' show LinearGradient, Style;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../basic/command/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

/// Windows 设置、设备和已安装应用列表里可展开的一行。
///
/// [expanded] 由调用方控制，便于一组条目只展开其中一个。[onChanged] 为空时
/// 标题只读。正文不嵌套在标题按钮里，滚动、文本输入及次级命令不会误触折叠。
/// 收起时释放正文子树；编辑草稿应保存在外部控制器里。
class WinExpander extends StatelessWidget {
  const WinExpander({
    super.key,
    required this.title,
    required this.expanded,
    required this.onChanged,
    required this.child,
    this.leading,
    this.description,
    this.detail,
    this.showChevron = true,
    this.focusNode,
  }) : tools = null,
       _panel = false;

  /// 经典管理工具使用的分组。带窄边框，正文直接贴边，适合嵌入表格。
  /// [tools] 独立于标题命令，可放搜索框和按钮。用 [IgnorePointer] 包裹只读摘要，
  /// 点击摘要也会展开或收起。宽度不足时工具区会换到下一行。
  const WinExpander.panel({
    super.key,
    required this.title,
    required this.expanded,
    required this.onChanged,
    required this.child,
    this.tools,
    this.focusNode,
  }) : leading = null,
       description = null,
       detail = null,
       showChevron = true,
       _panel = true;

  final String title;
  final bool expanded;
  final ValueChanged<bool>? onChanged;
  final Widget child;
  final Widget? leading, tools;
  final String? description, detail;
  final bool showChevron, _panel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget heading(Widget button) => Div(
      semantics: .new(expanded: expanded),
      child: CallbackShortcuts(
        bindings: {
          if (onChanged != null)
            SingleActivator(expanded != rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight): () =>
                onChanged!(!expanded),
        },
        child: button,
      ),
    );
    if (_panel) return _classic(context, skin, heading);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final label = <String>[title, ?description, ?detail].join('，');
    final small = Style(fontSize: 12, lineHeight: 1.5, color: .new(skin.dark ? 0xffc6c6c6 : 0xff606060));
    return Div(
      style: .new(bgColor: expanded ? .new(skin.dark ? 0xff353535 : 0xffe6e6e6) : const .new(0x00000000)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(
            WinCommandButton(
              semanticLabel: label,
              focusNode: focusNode,
              onPressed: onChanged == null ? null : () => onChanged!(!expanded),
              style: const Style(width: '100%', minHeight: 48, padding: EdgeInsets.all(8)),
              child: ExcludeSemantics(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final aside = detail != null && box.maxWidth >= 320 * scale;
                    return Row(
                      children: [
                        if (leading != null && box.maxWidth >= 120) ...[
                          SizedBox.square(dimension: 32, child: Center(child: leading)),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: const .new(fontSize: 14, lineHeight: 1.45)),
                              if (description != null) Text(description!, style: small),
                              if (detail != null && !aside) Text(detail!, style: small),
                            ],
                          ),
                        ),
                        if (aside) ...[
                          const SizedBox(width: 10),
                          Div(
                            style: .new(maxWidth: box.maxWidth * .36),
                            child: Text(detail!, style: small.merge(.new(textAlign: .end))),
                          ),
                        ],
                        if (showChevron && box.maxWidth >= 56) ...[
                          const SizedBox(width: 10),
                          WinIcon(expanded ? .up : .down, size: 13),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          if (expanded) Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 12), child: child),
        ],
      ),
    );
  }

  Widget _classic(BuildContext context, ControlSkin skin, Widget Function(Widget) heading) {
    final edge = skin.contrast ? skin.ink : Color(skin.dark ? 0xff727272 : 0xff858585);
    final light = Color(skin.dark ? 0xff525252 : 0xffffffff);
    final shade = Color(skin.dark ? 0xff2d2d2d : 0xffb6b6b6);
    final size = MediaQuery.textScalerOf(context).scale(15);
    final extent = math.max(27.0, size * 1.35 + 6);
    final line = skin.lineExtent(context);
    return Div(
      style: .new(
        options: skin.lines,
        padding: .all(line),
        bgColor: skin.paper,
        border: .all(borderColor: edge),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Div(
            style: .new(
              bgColor: skin.contrast ? skin.paper : null,
              gradient: skin.contrast ? null : LinearGradient(angle: 180, colors: [light, shade]),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final inset = math.max(96.0, size * title.runes.length + 22);
                final stacked = tools != null && box.maxWidth < inset + 32 + 11 * size;
                final button = heading(
                  WinCommandButton(
                    semanticLabel: title,
                    focusNode: focusNode,
                    height: extent,
                    width: box.maxWidth,
                    onPressed: onChanged == null ? null : () => onChanged!(!expanded),
                    style: const Style(padding: EdgeInsets.symmetric(horizontal: 6)),
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: .new(
                                color: skin.ink,
                                fontSize: 15,
                                lineHeight: 1.2,
                                maxLines: 1,
                                textOverflow: .ellipsis,
                              ),
                            ),
                          ),
                          if (box.maxWidth >= 40)
                            Div(
                              style: .new(
                                width: 18,
                                height: 18,
                                alignment: .center,
                                border: .all(borderColor: edge),
                                gradient: skin.contrast
                                    ? null
                                    : LinearGradient(
                                        angle: 180,
                                        colors: [light, shade, light],
                                        stops: const [0, .66, 1],
                                      ),
                                borderRadius: .circular(999),
                              ),
                              child: WinIcon(expanded ? .up : .down, size: 11, color: skin.ink),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
                if (tools == null) return button;
                if (stacked) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      button,
                      Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 4), child: tools),
                    ],
                  );
                }
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(child: button),
                    Div(
                      style: .new(minHeight: extent),
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(start: inset, end: 32),
                        child: Div(
                          style: .new(
                            alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
                            heightFactor: 1,
                          ),
                          child: tools,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (expanded) ...[
            Div(
              style: .new(options: skin.lines, height: line, bgColor: edge),
            ),
            child,
          ],
        ],
      ),
    );
  }
}
