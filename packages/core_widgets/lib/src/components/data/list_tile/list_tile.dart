part of 'index.dart';

/// 列表项由当前平台设置行高和选中外观。只有可点击的行才显示悬停和按下反馈。
///
/// 各槽位均支持 [Div.child] 接受的内容。单个槽位可自行包裹 [Div]，多行的间距和前缀宽度由 [ListGroup] 统一设置。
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
