import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text, Stack;
import 'package:android_ui/android_ui.dart';

import 'catalog.dart';
import 'previews/button.dart';
import 'previews/input.dart';
import 'previews/popup_menu.dart';
import 'previews/switch.dart';
import 'widgets/demo_code.dart';

/// 组件总览。每张卡片的预览、源码和完整示例均对应同一个组件。
class Overview extends StatelessWidget {
  const Overview({super.key, required this.open});

  /// 按示例编号打开完整组件页。
  final ValueChanged<String> open;

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final accent = vars.primary;
    final muted = vars.textColor.withValues(alpha: .66);
    Widget panel(String id, Widget sample) {
      final entry = Exhibit.named(id);
      return AndroidCard(
        style: .new(borderRadius: .circular(12)),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 20),
          child: Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      crossAxisAlignment: .center,
                      children: [
                        Text(entry.title, style: const .new(fontSize: 17, fontWeight: .w600)),
                        Text(entry.symbol, style: .new(fontSize: 12, color: muted)),
                      ],
                    ),
                  ),
                  AndroidIconButton(
                    key: ValueKey('open-$id'),
                    icon: Icons.arrow_forward,
                    tooltip: '查看${entry.title}',
                    onTap: (_) => open(id),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8, top: 12),
                child: Div(
                  style: .new(minHeight: 94),
                  child: Div(
                    style: .new(alignment: .centerStart),
                    child: sample,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8, top: 8),
                child: DemoCode(path: 'lib/src/previews/$id.dart', title: entry.title),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        _HeroPanel(dark: vars.isDark, m3: (ComponentProvider.of(context) as AndroidComponents).version == .m3),
        const SizedBox(height: 26),
        Row(
          children: [
            const Expanded(
              child: Text('交互预览', style: .new(fontSize: 19, fontWeight: .w700)),
            ),
            Text(
              '${Exhibit.all.length} 个示例',
              style: .new(color: muted, fontSize: 13, direction: .ltr),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, bounds) {
            final columns = bounds.maxWidth >= 760 ? 2 : 1;
            final width = (bounds.maxWidth - (columns - 1) * 20) / columns;
            return Wrap(
              spacing: 20,
              runSpacing: 20,
              children: [
                for (final preview in [
                  panel('button', ButtonPreview(onMore: () => open('button'))),
                  panel('input', const InputPreview()),
                  panel('switch', const SwitchPreview()),
                  panel('popup_menu', const PopupMenuPreview()),
                ])
                  SizedBox(width: width, child: preview),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        AndroidButton(
          type: .primary,
          variant: .text,
          style: Style(color: accent),
          onTap: (_) => open('form'),
          child: '打开完整表单示例',
        ),
      ],
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.dark, required this.m3});
  final bool dark, m3;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 510;
      return Div(
        style: .new(clipBehavior: .antiAlias, borderRadius: .circular(m3 ? 28 : 16)),
        child: Div(
          style: .new(bgColor: .new(m3 ? (dark ? 0xff4f378b : 0xffeaddff) : (dark ? 0xff382b60 : 0xffe9e4ff))),
          child: Stack(
            children: [
              PositionedDirectional(
                end: compact ? -70 : 0,
                top: 0,
                bottom: 0,
                width: compact ? 178 : box.maxWidth * .49,
                child: Div(
                  style: .new(transform: .scale(Directionality.of(context) == .rtl ? -1 : 1, 1)),
                  child: const CustomPaint(painter: _Paper()),
                ),
              ),
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(compact ? 20 : 32, 28, compact ? 80 : box.maxWidth * .42, 30),
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: 10,
                  children: [
                    Text(
                      m3 ? 'MATERIAL  DESIGN  3' : 'MATERIAL  DESIGN  2',
                      style: .new(
                        fontWeight: .bold,
                        letterSpacing: 1.8,
                        fontSize: 11,
                        color: Color(dark ? 0xffd8cbff : 0xff5c39b7),
                      ),
                    ),
                    Text(
                      '组件总览',
                      style: .new(
                        color: Color(dark ? 0xffffffff : 0xff291758),
                        fontSize: compact ? 28 : 36,
                        lineHeight: 1.24,
                        fontWeight: .w700,
                      ),
                    ),
                    Text(
                      '在顶栏切换 M2 / M3，比较同一组控件。',
                      style: .new(
                        color: .new(dark ? 0xffded7f6 : 0xff51426f),
                        lineHeight: 1.5,
                        direction: .ltr,
                        textAlign: Directionality.of(context) == .rtl ? .right : .left,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Overlapping sheets are drawn at the available aspect ratio; no external imagery.
class _Paper extends CustomPainter {
  const _Paper();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 440, size.height / 180);
    void paper(Path path, int color) {
      canvas.drawShadow(path, const Color(0x88342175), 6, false);
      canvas.drawPath(path, Paint()..color = Color(color));
    }

    paper(
      Path()
        ..moveTo(12, 182)
        ..lineTo(192, -4)
        ..lineTo(380, -4)
        ..lineTo(208, 182)
        ..close(),
      0xffac96f8,
    );
    paper(Path()..addOval(Rect.fromCircle(center: const Offset(264, 65), radius: 104)), 0xff6e47df);
    paper(
      Path()
        ..moveTo(336, -3)
        ..lineTo(444, -3)
        ..lineTo(444, 182)
        ..lineTo(164, 182)
        ..close(),
      0xff332582,
    );
    paper(
      Path()
        ..moveTo(116, 182)
        ..lineTo(204, 87)
        ..lineTo(292, 182)
        ..close(),
      0xffffad79,
    );
    paper(
      Path()
        ..moveTo(204, 87)
        ..lineTo(204, 182)
        ..lineTo(292, 182)
        ..close(),
      0xffff806c,
    );
    paper(Path()..addOval(Rect.fromCircle(center: const Offset(355, 44), radius: 34)), 0xffffd37b);
    paper(
      Path()
        ..moveTo(328, 182)
        ..lineTo(445, 60)
        ..lineTo(445, 182)
        ..close(),
      0xff51cfbf,
    );
  }

  @override
  bool shouldRepaint(_Paper oldDelegate) => false;
}
