import 'package:android_ui/src/core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

import '../../../commons/ripple.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 选区工具条。只提供外观与平台策略，命令、选区和浮层均由基础组件管理。
class const AndroidFloatingToolbar({
  super.key,
  required final List<MenuItem> items,

  /// 宿主计算的上/下方定位结果，决定更多菜单的首选展开侧。
  final bool isAbove = true,

  /// 外壳局部样式，优先于祖先以 [Tokens.floatingToolbar] 为键提供的 Style。
  final Style? style,

  /// 按钮局部样式，文字测量、主栏和更多菜单使用一致的字号及字重。
  final Style? actionStyle,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _buildM2(context);
}
