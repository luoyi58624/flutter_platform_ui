import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../modal_barrier.dart' show ModalFocusScope, ModalScrim;

/// 与 [show] 路由可单独使用的对话框面板。长标题随正文滚动，键盘进退不换编辑器。
class const Dialog({
  super.key,

  /// 直接传入 [Scroll] 时保留其滚动策略与留白。
  required final Object child,

  /// 自定义标题组件自行处理排版；文字标题使用 [titleStyle]。
  final Object? title,
  final Widget? footer,

  /// 整体替换面板外观。未指定时依次使用祖先 [Tokens.dialog] 和默认白底圆角面板。
  final Style? style,
  final Style titleStyle = const .new(fontSize: 18, fontWeight: .w600, padding: .only(bottom: 8)),
  final Style? bodyStyle,

  /// 正文留白。空间不足时顶部留白用作内联标题间距。
  final EdgeInsets padding = EdgeInsets.zero,

  /// 操作区单侧纵向留白。默认在短视口中减半。
  final double? footerInset,
  final bool dismissible = true,
}) extends StatelessWidget {
  double get _titleSize => titleStyle.fontSize ?? 16;
  double get _titleHeight => titleStyle.lineHeight ?? 1.4;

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

  @override
  Widget build(BuildContext context) {
    final headingInsets = titleStyle.padding?.resolve(Directionality.of(context)) ?? EdgeInsets.zero;
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(16);
    final field = math.max(56.0, scaler.scale(24) + 20);
    final titleLine = scaler.scale(_titleSize) * _titleHeight + headingInsets.top;

    Widget scrollBody(Scroll body) => Div(
      style: bodyStyle,
      child: Focus(
        canRequestFocus: false,
        includeSemantics: false,
        onFocusChange: _bodyFocus,
        child: _revealOnResize(body, line: line),
      ),
    );

    // 先扣除操作区，再判断标题能否固定。键盘挤压时把长标题并入正文滚动；
    // 正文始终在同一个 Scroll 下，不能在键盘进退时重新挂载输入框。
    Widget content(BuildContext context, BoxConstraints box, double minimum) {
      final label = title;
      final inline = label is String && child is! Scroll && !_fitsTitle(context, label, box, field, headingInsets);
      final heading = label is Widget
          ? label
          : Div(
              semantics: const .new(header: true),
              style: inline ? titleStyle.copyWith(padding: EdgeInsets.only(bottom: padding.top)) : titleStyle,
              child: label,
            );
      final body = child is Scroll
          ? child as Scroll
          : Scroll(
              primary: false,
              children: [
                Padding(
                  padding: inline ? padding.copyWith(top: headingInsets.top) : padding,
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [
                      if (inline) heading,
                      // 插入同类型的标题 Div 时，避免把编辑器原先的 Element 用作标题。
                      Div(key: const ValueKey('dialog-body'), child: child),
                    ],
                  ),
                ),
              ],
            );
      return Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (label != null && !inline)
            if (label is String && child is! Scroll)
              heading
            else
              _bounded(heading, math.min(box.maxHeight * .55, box.maxHeight - minimum)),
          Flexible(child: scrollBody(body)),
        ],
      );
    }

    return PopScope<Object?>(
      canPop: dismissible,
      child: Div(
        style:
            style ??
            StyleContext(context).getStyle(Tokens.dialog) ??
            const .new(
              bgColor: .new(0xffffffff),
              color: .new(0xff1b2738),
              borderRadius: .all(.circular(8)),
              padding: .all(16),
            ),
        child: LayoutBuilder(
          builder: (context, box) {
            // 自带 Scroll 的正文不能搬到标题滚动区。即使在横屏键盘上方，也给它保留一行完整的编辑空间。
            final fixed = title != null && (title is! String || child is Scroll);
            final inset = footerInset ?? (box.maxHeight < 176 ? 4.0 : 8.0);
            final base = footer == null ? 0.0 : 56.0;
            final shortTitle = fixed && box.maxHeight < field + titleLine + base;
            final minimum = shortTitle ? math.max(field, box.maxHeight - base) : field;
            final reserve = minimum + (fixed ? titleLine : 0);
            final framed = fixed || (footer != null && child is! Scroll);
            // 两倍字时操作文案可能是两行。多留的空间只是上限，单行按钮不占用多余高度。
            final action = footer is PreferredSizeWidget
                ? math.max(base, (footer as PreferredSizeWidget).preferredSize.height + 8)
                : base;
            final height = framed ? math.max(box.maxHeight, reserve + action) : box.maxHeight;
            final panel = Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [
                Flexible(
                  child: Div(
                    style: .new(maxHeight: height > box.maxHeight ? math.max(reserve, box.maxHeight - base) : height),
                    child: title == null && child is Scroll
                        ? scrollBody(child as Scroll)
                        : LayoutBuilder(builder: (context, box) => content(context, box, minimum)),
                  ),
                ),
                if (footer != null)
                  _bounded(
                    Padding(
                      // 一个操作区和两行输入框都放不下时，让出纵向空间，不缩小按钮。
                      padding: .symmetric(horizontal: 8, vertical: inset),
                      child: footer!,
                    ),
                    math.min(height * .7, math.max(base, height - reserve)),
                    end: true,
                  ),
              ],
            );
            if (!framed) return panel;
            // 一行字段加一个真实操作热区仍放不下时，允许整体短距离滚动。
            return _bounded(
              Div(
                style: .new(maxHeight: height),
                child: panel,
              ),
              box.maxHeight,
              end: fixed,
            );
          },
        ),
      ),
    );
  }

  /// 子路由打开期间，旋转或软键盘可能已使原字段移出正文。焦点回到正文时，
  /// 视口未必再次变动；等焦点落定后只显露实际接焦控件，不主动请求焦点。
  static void _bodyFocus(bool focused) {
    if (!focused) return;
    final target = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = target?.context;
      if (context != null && context.mounted && target!.hasPrimaryFocus) {
        context.findRenderObject()?.showOnScreen();
      }
    });
  }

  /// 旋转时键盘可能变矮，正文视口却缩得更多。仅在布局改变后显露本层焦点，
  /// 不监听普通滚动，也不干涉其他对话框和内层滚动容器。
  static Widget _revealOnResize(Scroll body, {double? line}) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (n) {
      final metrics = n.metrics;
      if (n.depth == 0 && metrics.axis == .vertical && metrics.maxScrollExtent > metrics.minScrollExtent) {
        _revealFocus(body, n.context, metrics.viewportDimension, line);
      }
      return false;
    },
    child: body,
  );

  static void _revealFocus(Scroll body, BuildContext source, double viewport, double? line) {
    final target = FocusManager.instance.primaryFocus?.context;
    if (target == null || !target.mounted || !source.mounted) return;
    final state = Scroll.maybeOf(source);
    if (state == null || !state.mounted || state.widget != body || Scroll.maybeOf(target) != state) return;
    // SDK 输入框内部也可能有自己的滚动区。只显露与面板同属一个窗口的焦点。
    final outer = state.context.findAncestorStateOfType<ScrollableState>();
    if (source.findAncestorStateOfType<ScrollableState>() != outer ||
        target.findAncestorStateOfType<ScrollableState>() != outer) {
      return;
    }
    final render = target.findRenderObject();
    if (render == null || !render.attached) return;
    if (line == null) {
      render.showOnScreen(rect: render.paintBounds.inflate(3));
      return;
    }
    // 焦点本身优先；余量先让给选区手柄或一行字段错误，再显露上方的标签。
    final rect = render.paintBounds;
    final room = viewport - rect.height;
    final below = room > 0 && room < line + 8 ? room / 2 : room.clamp(0.0, line + 8);
    final above = (room - below).clamp(0.0, line * 2);
    render.showOnScreen(rect: Rect.fromLTRB(rect.left, rect.top - above, rect.right, rect.bottom + below));
  }

  /// 仅在标题可能占满剩余空间时排版测量，给正文留出一行输入框及顶部留白。
  bool _fitsTitle(BuildContext context, String label, BoxConstraints box, double field, EdgeInsets headingInsets) {
    final room = box.maxHeight - field - padding.top - headingInsets.vertical;
    if (room <= 0) return false;
    final scaler = MediaQuery.textScalerOf(context);
    if (room >= label.length * scaler.scale(_titleSize) * _titleHeight) return true;
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: Div.of(context).textStyle
            .copyWith(fontSize: _titleSize, fontWeight: titleStyle.fontWeight, height: _titleHeight),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout(maxWidth: (box.maxWidth - headingInsets.horizontal).clamp(0.0, double.infinity));
    final fits = painter.height <= room;
    painter.dispose();
    return fits;
  }

  /// 操作按钮换行或自定义标题过大时允许局部滚动，不能让它们挤掉整个正文。
  static Widget _bounded(Widget content, double height, {bool end = false}) => Div(
    style: .new(maxHeight: height),
    child: _revealOnResize(Scroll(reverse: end, dragStartBehavior: .down, children: [content])),
  );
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
  Widget buildModalBarrier() => Div(
    semantics: barrierDismissible && !ignoreModalPointer
        ? .new(label: barrierLabel, button: true, onTap: _dismiss)
        : null,
    child: ModalScrim(
      animation: animation!,
      color: barrierColor,
      curve: curve,
      ignorePointer: ignoreModalPointer,
      onDismiss: barrierDismissible ? _dismiss : null,
    ),
  );

  @override
  Widget buildPage(BuildContext context, animation, secondaryAnimation) => themes.wrap(
    Directionality(
      textDirection: textDirection,
      child: PopScope<T>(
        canPop: barrierDismissible,
        child: Div(
          semantics: const .new(explicitChildNodes: true, properties: .new(scopesRoute: true)),
          child: SafeArea(
            child: Padding(
              padding: MediaQuery.viewInsetsOf(context) + insetPadding.resolve(textDirection),
              child: Div(
                style: .new(alignment: alignment, direction: textDirection),
                // 约束和命中使用同一个面板；透明面板的空白处也不能点穿。
                child: Div(
                  style: .new(
                    bgColor: const .new(0x00000000),
                    minWidth: constraints.minWidth,
                    maxWidth: constraints.maxWidth.isFinite ? constraints.maxWidth : null,
                    minHeight: constraints.minHeight,
                    maxHeight: constraints.maxHeight.isFinite ? constraints.maxHeight : null,
                  ),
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
  );

  @override
  Widget buildTransitions(BuildContext context, animation, secondaryAnimation, Widget child) => FadeTransition(
    // 不使用会保留初始方向的 CurvedAnimation，中途关闭也立即切换退出曲线。
    opacity: animation.drive(CurveTween(curve: animation.status == .reverse ? reverseCurve : curve)),
    child: child,
  );
}
