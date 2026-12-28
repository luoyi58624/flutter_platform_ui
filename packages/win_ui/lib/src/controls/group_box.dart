import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widgets.dart';

import '../components.dart';
import 'skin.dart';

/// Windows 经典对话框的带标题分组框。标题沿起始边排版，默认使用当前面板底色遮挡边线。
/// 放在非标准底色上时传 [background]；标题始终保持一行，正文按可用宽度自然换行。
class const WinGroupBox({
  super.key,
  required final String title,
  required final Widget child,
  final Color? background,
  final EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(12, 8, 12, 12),
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final font = skin.classic ? skin.controlFontSize : 13.0;
    final h = math.max(16.0, MediaQuery.textScalerOf(context).scale(font) * 1.32);
    final pixel = skin.classic ? 1 / MediaQuery.devicePixelRatioOf(context) : 1.0;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: title,
      child: Stack(
        children: [
          Positioned.fill(
            top: (h / 2).floorToDouble(),
            child: skin.classic
                ? Div(
                    style: .new(
                      options: const .new(pixelSnap: true, physicalPixels: true, isAntiAlias: false),
                      border: .all(borderColor: .new(skin.dark ? 0xff666666 : 0xffdcdcdc)),
                    ),
                  )
                : DecoratedBox(
                    decoration: BoxDecoration(
                      border: .all(color: skin.contrast ? skin.ink : .new(skin.dark ? 0xff666666 : 0xffd1d1d1)),
                      borderRadius: .circular(skin.aero ? 3 : 0),
                    ),
                  ),
          ),
          Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              SizedBox(
                height: h,
                child: Padding(
                  padding: .symmetric(horizontal: skin.classic ? 5 * pixel : 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ColoredBox(
                      color: background ?? skin.paper,
                      child: Padding(
                        padding: .symmetric(horizontal: skin.classic ? 3 * pixel : 4),
                        child: ExcludeSemantics(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: .new(
                              fontFamily: skin.controlFamily,
                              fontFamilyFallback: WinComponents.fontFallback,
                              fontSize: font,
                              height: 1.23,
                              color: skin.controlInk,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ],
      ),
    );
  }
}
