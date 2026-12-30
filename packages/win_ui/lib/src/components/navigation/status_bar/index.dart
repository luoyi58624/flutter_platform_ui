import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/style.dart' as core show BorderSide;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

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
    final side = core.BorderSide(borderColor: line);
    final rtl = Directionality.of(context) == .rtl;
    return Div(
      style: .new(
        options: skin.lines,
        height: math.max(23.0, 16 * scale + 6),
        bgColor: skin.contrast ? skin.paper : .new(skin.dark ? 0xff252525 : 0xfff0f0f0),
        color: skin.ink,
        fontSize: 12,
        lineHeight: 1.25,
        border: .only(borderTop: side),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final fields = <Widget>[];
          var free = box.maxWidth;
          for (final part in parts) {
            final width = part.width * math.max(1.0, scale);
            if (fields.isNotEmpty && free < width) break;
            fields.add(
              Div(
                style: .new(
                  options: skin.lines,
                  width: math.min(free, width),
                  padding: const .directional(start: 8, end: 4),
                  alignment: rtl ? .centerRight : .centerLeft,
                  border: rtl ? .only(borderRight: side) : .only(borderLeft: side),
                ),
                child: part.child,
              ),
            );
            free -= width;
          }
          return Row(
            crossAxisAlignment: .stretch,
            children: [
              Expanded(
                child: message == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const .symmetric(horizontal: 8),
                        child: Div(
                          style: .new(
                            alignment: rtl ? .centerRight : .centerLeft,
                            maxLines: 1,
                            textOverflow: .ellipsis,
                          ),
                          child: message,
                        ),
                      ),
              ),
              ...fields,
            ],
          );
        },
      ),
    );
  }
}
