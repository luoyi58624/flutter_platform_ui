import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/physics.dart' show SpringSimulation, Tolerance;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter/widgets.dart' as flutter show Align, Animation;

import '../../components/index.dart' show ComponentProvider;
import '../../components/token.dart' show TokenExt, Tokens;
import '../../extensions/axis.dart' show AxisDirectionExt;
import '../../extensions/color.dart' show ColorExt;
import '../../official_widgets.dart';
import '../div/index.dart' show Div, DragEventDetails, Event, KeepFocusScope, Style;
import '../div/style/context.dart' show StyleContextAccess;
import '../modal/barrier.dart' show ModalScrim;
import '../scroll/index.dart' show NestedScroll, NestedScrollParent, ScrollDeltaSource;

part 'interaction.dart';
part 'panel.dart';
part 'route.dart';

/// 同轴滚动内容与抽屉在一次拖动中的交接方式。
///
/// 内容起手时已经贴住关闭方向的边界，向外拖动总能带动抽屉。
enum DrawerScrollMode {
  /// 起手选定后不再交接，抵达边界需松手重拖。
  locked,

  /// 内容到边后可拖动抽屉，抽屉完全展开后又可滚动内容。
  continuous,

  /// 抽屉完全展开后可继续滚动内容，内容到边后需松手才能拖动抽屉。
  expandThenScroll,
}

/// 根据停靠边提供面板的默认尺寸、圆角和配色。实例上的样式最后合并。
typedef DrawerStyleBuilder = Style Function(BuildContext context, AxisDirection placement);

/// 在当前导航器中展示抽屉，无需安装全局服务。
abstract final class Drawer {
  /// 从 [placement] 所在边缘滑入，返回 `Navigator.pop(context, result)` 传入的结果。
  ///
  /// 左右抽屉用 [Style.width]，上下抽屉用 [Style.height]，支持像素和百分比。
  /// [dismissible] 为 false 时，遮罩点击、返回键及拖动均不能关闭抽屉。
  /// [ignoreModalPointer] 让面板外的事件穿透到底层页面，拖动只从面板内起手。
  /// [nestedScrollMode] 决定同轴列表和面板如何交接一次触摸拖动。
  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    AxisDirection placement = .right,
    Style? style,
    bool dismissible = true,
    DrawerScrollMode nestedScrollMode = .locked,
    Color modalColor = const Color(0x99000000),
    bool ignoreModalPointer = false,
  }) {
    final navigator = Navigator.of(context);
    return navigator.push(
      _DrawerRoute<T>(
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        panel: _DrawerPanel(placement: placement, style: style, child: child),
        barrierDismissible: dismissible,
        barrierColor: modalColor,
        ignoreModalPointer: ignoreModalPointer,
        nestedScrollMode: nestedScrollMode,
      ),
    );
  }
}
