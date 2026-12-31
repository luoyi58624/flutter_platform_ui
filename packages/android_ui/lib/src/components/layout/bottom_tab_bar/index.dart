import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show BottomTabBar, BottomTabBarItem;

import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 底部导航栏。选中项由外部控制，安全区、焦点和语义由 [BottomTabBar] 处理。
class const AndroidBottomTabBar({
  super.key,
  required final int selectedIndex,
  required final List<BottomTabBarItem> children,
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => context.useM3 ? _buildM3(context) : _buildM2(context);
}
