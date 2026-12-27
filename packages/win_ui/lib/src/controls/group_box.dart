import 'dart:math' as math;

import 'package:flutter/widgets.dart';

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
    final h = math.max(16.0, MediaQuery.textScalerOf(context).scale(13) * 1.32);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: title,
      child: Stack(
        children: [
          Positioned.fill(
            top: (h / 2).floorToDouble(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: skin.contrast ? skin.ink : Color(skin.dark ? 0xff666666 : 0xffd1d1d1)),
                borderRadius: BorderRadius.circular(skin.aero ? 3 : 0),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: h,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ColoredBox(
                      color: background ?? skin.paper,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ExcludeSemantics(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, height: 1.23, color: skin.ink),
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
