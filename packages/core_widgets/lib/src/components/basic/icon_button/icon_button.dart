import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElFieldGenerator, ElMergeModel, ElModelGenerator;

import '../../app/index.dart' show Components, ThemeType, TokenExt, Tokens;
import '../../overlays/tooltip/tooltip.dart' show Tooltip;
import '../button/button.dart' show Button;

part 'state.dart';
part 'theme.dart';
part 'icon_button.g.dart';

/// 只显示图标的按钮。用 [tooltip] 提示操作，或通过 [semanticLabel] 单独指定读屏名称。
/// 热区和图标样式由 [Tokens.iconButton] 提供，不继承普通按钮的最小宽度和内边距。
class const IconButton({
  super.key,

  /// 字体图标、矢量图标或自定义组件。
  required final Object icon,

  /// 指针、键盘和读屏共用的激活动作。
  final EventHandler<TapEventDetails>? onTap,

  /// 完整交互配置，显式的 [Event.onTap] 优先于 [onTap]。
  final Event? event,

  /// 悬停或长按时的提示。未指定或为空时不创建提示组件。
  final String? tooltip,

  /// 只向读屏提供的操作名称。
  final String? semanticLabel,

  /// 禁止激活，保留图标和操作名称。
  final bool disabled = false,

  /// 保留原图标的位置，显示进度环并禁止重复激活。
  final bool loading = false,

  /// 平台用于绘制图标的语义色。
  final ThemeType? type,

  /// 按字段覆盖 [Tokens.iconButton] 提供的热区和图标样式。
  final Style? style,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  IconButtonState createState() => Components.instance.createIconButtonState();
}
