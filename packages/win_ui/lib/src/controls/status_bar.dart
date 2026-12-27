import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'skin.dart';

/// 状态栏中的一个分区。宽度包含分隔线和内边距，按系统文字倍率同步放大。
class const WinStatusPart(final double width, final Widget child) {
  this : assert(width >= 16 && width < double.infinity);
}

/// 经典窗口状态栏。左侧 [message] 占用剩余空间，右侧 [parts] 按声明顺序排列。
///
/// 窗口缩小时从末尾依次隐藏放不下的分区，首项保留，文字过长则省略。
/// 适合编辑器行列号、缩放率、编码等；可用 ValueListenableBuilder 局部刷新单个分区。
class const WinStatusBar({super.key, final Widget? message, final List<WinStatusPart> parts = const []})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final line = skin.contrast ? skin.ink : Color(skin.dark ? 0xff494949 : 0xffd7d7d7);
    return Container(
      height: math.max(23, 16 * scale + 6),
      decoration: BoxDecoration(
        color: skin.contrast ? skin.paper : Color(skin.dark ? 0xff252525 : 0xfff0f0f0),
        border: Border(top: BorderSide(color: line)),
      ),
      child: DefaultTextStyle.merge(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: skin.ink, fontSize: 12, height: 1.25),
        child: LayoutBuilder(
          builder: (context, box) {
            final fields = <Widget>[];
            var free = box.maxWidth;
            for (final part in parts) {
              final width = part.width * math.max(1.0, scale);
              if (fields.isNotEmpty && free < width) break;
              fields.add(
                Container(
                  width: math.min(free, width),
                  padding: const EdgeInsetsDirectional.only(start: 7, end: 4),
                  alignment: AlignmentDirectional.centerStart,
                  decoration: BoxDecoration(
                    border: BorderDirectional(start: BorderSide(color: line)),
                  ),
                  child: part.child,
                ),
              );
              free -= width;
            }
            return Row(
              children: [
                Expanded(
                  child: message == null
                      ? const SizedBox.shrink()
                      : Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: message),
                ),
                ...fields,
              ],
            );
          },
        ),
      ),
    );
  }
}
