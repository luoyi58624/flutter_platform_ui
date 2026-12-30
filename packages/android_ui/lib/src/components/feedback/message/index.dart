import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Notice, NoticeController, OverlayTransition, Scaffold;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/ripple.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 底部消息面板，可展示多行文字或包含撤销动作的自定义内容。
class const AndroidMessage({
  super.key,
  required final Object message,
  final ThemeType? type,
  final Style? style,

  /// 显示右侧关闭按钮，默认不显示。
  final bool showClose = false,

  /// 关闭按钮的事件；show 创建的面板自动连接通知句柄。
  final VoidCallback? onClose,

  /// 关闭按钮的本地化读屏文案。
  final String closeLabel = '关闭消息',
}) extends StatelessWidget {
  /// 默认显示 3 秒，0 表示常驻；新消息替换旧消息，但不影响 Toast。
  ///
  /// 250ms 从底栏上方滑入/滑出，自动避开键盘、安全区和屏幕底角。
  /// 返回句柄可主动 close，closed 在退场移除后完成。
  static NoticeController show(
    BuildContext context,
    Object message, {
    ThemeType? type,
    Duration duration = const Duration(seconds: 3),
    Style? style,
    bool showClose = false,
    String closeLabel = '关闭消息',
    bool rootOverlay = true,
  }) => Notice.show(
    context,
    group: AndroidMessage,
    duration: duration,
    rootOverlay: rootOverlay,
    builder: (context, notice) => _MessageOverlay(
      notice: notice,
      child: AndroidMessage(
        message: message,
        type: type,
        style: style,
        showClose: showClose,
        closeLabel: closeLabel,
        onClose: notice.close,
      ),
    ),
  );

  /// 只关闭当前 Overlay 的 M2 消息，不关闭 Toast 或其他通知分组。
  static Future<void> closeAll(BuildContext context, {bool rootOverlay = true}) =>
      Notice.closeAll(context, group: AndroidMessage, rootOverlay: rootOverlay);

  @override
  Widget build(BuildContext context) => _buildM2(context);
}
