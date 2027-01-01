import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show GroupBoxState, GroupBoxThemeData;
import 'package:core_widgets/cores.dart' show Div, Positioned, Stack, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../skin/index.dart';

/// Windows 组框把标题放在首条边线上。底色取标题样式，正文留白取内容样式。
class WinGroupBoxState extends GroupBoxState {
  @override
  Widget buildGroup(GroupBoxThemeData theme) {
    final skin = ControlSkin.of(context);
    final caption = widget.title;
    final custom = theme.titleStyle?.merge(widget.titleStyle) ?? widget.titleStyle;
    final font = custom?.fontSize ?? (skin.classic ? skin.controlFontSize : 13.0);
    final height = caption == null ? 0.0 : math.max(16.0, MediaQuery.textScalerOf(context).scale(font) * 1.32);
    final pixel = skin.classic ? 1 / MediaQuery.devicePixelRatioOf(context) : 1.0;
    final edge = skin.contrast
        ? skin.ink
        : Color(
            skin.dark
                ? 0xff666666
                : skin.classic
                ? 0xffdcdcdc
                : 0xffd1d1d1,
          );
    return Stack(
      children: [
        Positioned.fill(
          top: (height / 2).floorToDouble(),
          child: Div(
            style: .new(
              options: skin.classic ? const .new(pixelSnap: true, physicalPixels: true, isAntiAlias: false) : null,
              border: .all(borderColor: edge),
              borderRadius: skin.aero ? .circular(3) : null,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (_, box) => Column(
            mainAxisSize: .min,
            crossAxisAlignment: box.hasBoundedWidth ? .stretch : .start,
            children: [
              if (caption != null)
                Div(
                  style: .new(
                    height: height,
                    padding: .symmetric(horizontal: skin.classic ? 5 * pixel : 8),
                    alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
                  ),
                  child: Div(
                    semantics: const .new(container: true, header: true),
                    style: Style(
                      bgColor: skin.paper,
                      padding: .symmetric(horizontal: skin.classic ? 3 * pixel : 4),
                      color: skin.controlInk,
                      fontSize: font,
                      lineHeight: 1.23,
                      maxLines: 1,
                      textOverflow: .ellipsis,
                    ).merge(custom),
                    child: caption is String ? Text(caption) : caption,
                  ),
                ),
              Div(
                key: const ValueKey(#groupContent),
                style: const Style(padding: .fromLTRB(12, 8, 12, 12))
                    .merge(theme.contentStyle)
                    .merge(widget.contentStyle),
                child: widget.child,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
