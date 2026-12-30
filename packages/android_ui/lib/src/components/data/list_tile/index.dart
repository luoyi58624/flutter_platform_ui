import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show ListGroup, ListTile;

import '../../../commons/row_ink.dart';

part 'm2.dart';
part 'm3.dart';

/// 自定义菜单中的列表行沿用命令菜单的 24 图标槽和 48 最小行高，不影响普通列表和局部覆盖。
extension AndroidMenuTiles on StyleContext {
  Style get menuTileStyle => const Style(
    minHeight: 48,
    iconSize: 20,
    fontWeight: .w500,
    vars: {#_tileIconSlot: Style(minWidth: 24, alignment: .center, heightFactor: 1)},
  ).merge(getStyle(Tokens.listTile));
}

/// Material 2 列表行。布局、键盘、读屏和内嵌控件的点击由 [ListTile] 处理。
class const AndroidListTile({
  super.key,

  /// 行标题，支持文字和自定义组件。
  required final Object title,

  /// 补充说明。提供时按双行的最小高度布局，长文本可继续撑高。
  final Object? subtitle,

  /// 起始侧的图标或组件。默认给图标和头像留 40 的空间，较宽的自定义内容按实际宽度排布。
  final Object? leading,

  /// 结束侧的图标、控件或简短信息。字符串按辅助信息排版，省略时不添加导航箭头。
  final Object? trailing,

  /// 由外部维护的选中状态。
  final bool selected = false,

  /// 禁用整行及其内部控件。
  final bool disabled = false,

  /// 点击、键盘和读屏激活整行时调用。未设置时不添加行波纹。
  final EventHandler<TapEventDetails>? onTap,

  /// 局部样式，优先于祖先以 [Tokens.listTile] 为键提供的行样式。
  final Style? style,
}) extends StatelessWidget {
  static const _inset = 16.0;
  static const _leading = 40.0;
  static const _slot = Style(minWidth: _leading, alignment: .center, heightFactor: 1);

  /// 使用默认间距、带前缀的行的标题起边，可用于分隔线缩进。无前缀的行仍从 16 开始。
  static const titleInset = _inset + _leading + _inset;

  @override
  Widget build(BuildContext context) => _buildM2(context);
}
