import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, precisionErrorTolerance;
import 'package:flutter/physics.dart' show SpringSimulation, Tolerance;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../../app/index.dart' show Components, TokenExt, Tokens;
import '../modal_barrier.dart' show ModalFocusScope, ModalScrim;

part 'interaction.dart';
part 'panel.dart';
part 'route.dart';
part 'style.dart';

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
    Color? modalColor,
    bool ignoreModalPointer = false,
  }) {
    final navigator = Navigator.of(context);
    final components = Components.instance;
    final scrim = modalColor ?? components.modalDefaults(context).modalColor;
    return navigator.push(
      _DrawerRoute<T>(
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        textDirection: Directionality.of(context),
        panel: .new(
          placement: placement,
          style: components.drawerStyle(context, placement, style, scrim),
          modalColor: scrim,
          child: child,
        ),
        barrierDismissible: dismissible,
        barrierColor: scrim,
        ignoreModalPointer: ignoreModalPointer,
        nestedScrollMode: nestedScrollMode,
      ),
    );
  }
}
