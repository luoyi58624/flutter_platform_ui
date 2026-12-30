import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show AppBar, Scaffold;
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;

import '../../../commons/contrast.dart';
import '../../../commons/shadow.dart';
import '../../basic/icon_button/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 顶栏。导航、状态栏和正文滚动由 [AppBar] 处理。
class const AndroidAppBar({
  super.key,

  /// 起始侧的操作，例如打开抽屉的按钮。指定后优先于自动返回按钮。
  final Widget? leading,

  /// 当页面可返回且未提供 [leading] 时显示返回或关闭按钮。
  final bool automaticallyImplyLeading = true,

  /// 标题，可以是字符串或自定义组件。
  final Object? title,

  /// 末尾操作，按阅读顺序排列。
  final List<Widget> actions = const [],

  /// 不预留状态栏空间，也不修改系统图标明暗。
  final bool ignoreStatusBar = false,

  /// 仅覆盖当前顶栏的外观，未指定的字段继承祖先的 [AppBarThemeData]。
  final AppBarThemeData? themeData,
}) extends StatelessWidget implements PreferredSizeWidget {
  @override
  Size get preferredSize => Size.fromHeight(Style.resolveLength(themeData?.style?.height, double.infinity) ?? 56);

  /// 仅在 M2 顶栏中使用品牌按钮，路由判断和退出仍由基础顶栏负责。
  static Widget _backButton(BuildContext context, {required bool close, required EventHandler<TapEventDetails> onTap}) {
    final icons = ComponentProvider.of(context).icons;
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    return AndroidIconButton(
      icon: close ? icons.close : icons.back,
      tooltip: close ? labels?.closeButtonTooltip : labels?.backButtonTooltip,
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) => _buildM2(context);
}
