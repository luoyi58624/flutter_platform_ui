import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart' as flutter show Align, Animation, ConstrainedBox, Semantics;

import '../modal_barrier.dart' show ModalFocusScope, ModalScrim;

/// 不依赖 MaterialApp 的模态对话框路由，外观由调用方提供。
abstract final class Dialog {
  /// 在最近的导航器展示 [builder]，显式 `Navigator.pop(context, result)` 返回业务结果。
  ///
  /// 自动捕获调用处主题与排版方向、闭环管理焦点，并避开安全区和软键盘。
  /// [dismissible] 只控制遮罩及系统返回，显式 pop 始终可用；遮罩关闭也尊重子树 PopScope。
  /// [ignoreModalPointer] 仅允许面板外的指针穿透，不改变模态焦点和返回键行为。
  /// [barrierLabel] 可传入本地化的关闭说明，默认使用 `Dismiss`。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool dismissible = true,
    Color modalColor = const Color(0x99000000),
    bool ignoreModalPointer = false,
    bool useRootNavigator = false,
    AlignmentGeometry alignment = Alignment.center,
    EdgeInsetsGeometry insetPadding = const EdgeInsets.all(10),
    BoxConstraints constraints = const BoxConstraints(maxWidth: 560),
    Duration duration = const Duration(milliseconds: 150),
    Curve curve = Curves.decelerate,
    Curve reverseCurve = const FlippedCurve(Curves.decelerate),
    String? barrierLabel,
    RouteSettings? settings,
  }) {
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    return navigator.push(
      _DialogRoute<T>(
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        textDirection: Directionality.of(context),
        builder: builder,
        barrierDismissible: dismissible,
        barrierColor: modalColor,
        barrierLabel: barrierLabel ?? 'Dismiss',
        ignoreModalPointer: ignoreModalPointer,
        alignment: alignment,
        insetPadding: insetPadding,
        constraints: constraints,
        transitionDuration: duration,
        curve: curve,
        reverseCurve: reverseCurve,
        settings: settings,
      ),
    );
  }
}

/// 面板和遮罩共用进度，进出只改变透明度，不引入位移或缩放。
class _DialogRoute<T> extends PopupRoute<T> {
  _DialogRoute({
    required this.themes,
    required this.textDirection,
    required this.builder,
    required this.barrierDismissible,
    required this.barrierColor,
    required this.barrierLabel,
    required this.ignoreModalPointer,
    required this.alignment,
    required this.insetPadding,
    required this.constraints,
    required this.transitionDuration,
    required this.curve,
    required this.reverseCurve,
    super.settings,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  final CapturedThemes themes;
  final TextDirection textDirection;
  final WidgetBuilder builder;
  final bool ignoreModalPointer;
  final AlignmentGeometry alignment;
  final EdgeInsetsGeometry insetPadding;
  final BoxConstraints constraints;
  final Curve curve;
  final Curve reverseCurve;

  @override
  final bool barrierDismissible;
  @override
  final Color barrierColor;
  @override
  final String barrierLabel;
  @override
  final Duration transitionDuration;

  /// 使用 maybePop 而非强制 pop，保留异步操作和自定义内容的关闭门禁。
  void _dismiss() {
    if (isCurrent) navigator?.maybePop();
  }

  @override
  Widget buildModalBarrier() => flutter.Semantics(
    label: barrierDismissible && !ignoreModalPointer ? barrierLabel : null,
    button: barrierDismissible && !ignoreModalPointer ? true : null,
    onTap: barrierDismissible && !ignoreModalPointer ? _dismiss : null,
    child: ModalScrim(
      animation: animation!,
      color: barrierColor,
      curve: curve,
      ignorePointer: ignoreModalPointer,
      onDismiss: barrierDismissible ? _dismiss : null,
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    flutter.Animation<double> animation,
    flutter.Animation<double> secondaryAnimation,
  ) => themes.wrap(
    Directionality(
      textDirection: textDirection,
      child: PopScope<T>(
        canPop: barrierDismissible,
        child: flutter.Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          child: SafeArea(
            child: Padding(
              padding: MediaQuery.viewInsetsOf(context) + insetPadding.resolve(textDirection),
              child: flutter.Align(
                alignment: alignment,
                child: flutter.ConstrainedBox(
                  constraints: constraints,
                  // 始终隔开面板命中区域，透明面板的空白处也不能点穿。
                  child: Div(
                    style: const Style(bgColor: Color(0x00000000)),
                    child: ModalFocusScope(
                      autofocus: requestFocus,
                      child: KeepFocusScope(child: Builder(builder: builder)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    flutter.Animation<double> animation,
    flutter.Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    // 不使用会保留初始方向的 CurvedAnimation，中途关闭也立即切换退出曲线。
    opacity: animation.drive(CurveTween(curve: animation.status == .reverse ? reverseCurve : curve)),
    child: child,
  );
}
