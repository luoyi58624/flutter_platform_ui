/// 桌面示例统一从过滤后的基础入口取布局与绘制类型。
/// 同名控件使用内核实现，不能从 Flutter 的整包导出绕过过滤。
library;

export 'package:core_widgets/flutter_widgets.dart';
export 'package:flutter/semantics.dart' show SemanticsProperties;
export 'package:core_widgets/cores.dart'
    show Div, EventEngin, Image, PointerEventDetails, Positioned, Semantics, Stack, Text;
export 'package:core_widgets/style.dart' show Border, BorderSide, BoxShadow, LinearGradient;
export 'package:win_ui/win_ui.dart';
