part of 'index.dart';

/// 列表项由当前平台设置行高和选中外观。只有可点击的行才显示悬停和按下反馈。
///
/// 各槽位均支持 [Div.child] 接受的内容。需要独立样式时可直接传入带样式的 [Div]。
class const ListTile({
  super.key,

  /// 正文标题，占用前后缀之间的剩余宽度。
  required final Object title,

  /// 排在标题下方的补充内容。
  final Object? subtitle,

  /// 正文前的图标或控件。
  final Object? leading,

  /// 正文后的内容。平台可在未指定时补充导航指示。
  final Object? trailing,

  /// 覆盖组内或默认行外观，支持 [Style.onSelected]、[Style.onDisabled] 等状态样式。
  final Style? style,

  /// 前缀、正文、后缀之间的水平间距。默认沿用 [ListGroup.spacing]，独立使用时按当前平台设置。
  final double? spacing,

  /// 前缀槽宽度，设置后即使没有前缀也会占位。默认沿用 [ListGroup.leadingWidth]。
  final double? leadingWidth,

  /// 是否禁用整行及其内部控件。
  final bool disabled = false,

  /// 当前选中状态，由调用方维护。
  final bool selected = false,

  /// 点击、键盘或读屏激活整行时调用。行内按钮、开关等控件独立响应。
  final EventHandler<TapEventDetails>? onTap,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  ListTileState createState() => Components.instance.createListTileState();
}
