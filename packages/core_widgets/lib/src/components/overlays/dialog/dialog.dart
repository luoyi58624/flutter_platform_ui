import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show Components, Tokens;
import '../modal_barrier.dart' show ModalFocusScope, ModalScrim;

part 'style.dart';

/// 与 [show] 路由可单独使用的对话框面板。长标题随正文滚动，键盘进退不换编辑器。
class const Dialog({
  super.key,

  /// 直接传入 [Scroll] 时保留其滚动策略与留白。
  required final Object child,

  /// 自定义组件自行排版，文字标题由平台实现排版。
  final Object? title,
  final Widget? footer,

  /// 整体替换面板外观。未指定时依次使用祖先 [Tokens.dialog] 和默认白底圆角面板。
  final Style? style,

  /// 是否允许用户返回。显式 pop 不受影响。
  final bool dismissible = true,
}) extends StatefulWidget {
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
    Color? modalColor,
    bool ignoreModalPointer = false,
    bool useRootNavigator = false,
    AlignmentGeometry alignment = .center,
    EdgeInsetsGeometry? insetPadding,
    BoxConstraints? constraints,
    Duration duration = const .new(milliseconds: 150),
    Curve curve = Curves.decelerate,
    Curve reverseCurve = const FlippedCurve(Curves.decelerate),
    String? barrierLabel,
    RouteSettings? settings,
  }) {
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    final defaults = Components.instance.dialogDefaults(context);
    return navigator.push(
      _DialogRoute<T>(
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        textDirection: Directionality.of(context),
        builder: builder,
        barrierDismissible: dismissible,
        barrierColor: modalColor ?? defaults.modalColor,
        barrierLabel: barrierLabel ?? 'Dismiss',
        ignoreModalPointer: ignoreModalPointer,
        alignment: alignment,
        insetPadding: insetPadding ?? defaults.insetPadding,
        constraints: constraints,
        maxWidth: defaults.maxWidth,
        transitionDuration: duration,
        curve: curve,
        reverseCurve: reverseCurve,
        settings: settings,
      ),
    );
  }

  @override
  // ignore: no_logic_in_create_state
  DialogState createState() => Components.instance.createDialogState();
}

/// 长标题随正文滚动，输入区不因键盘进退重新挂载。
class DialogState extends State<Dialog> {
  @override
  Widget build(BuildContext context) =>
      buildDialog(style: widget.style ?? StyleContext(context).getStyle(Tokens.dialog) ?? _defaultDialogStyle);

  /// 标题、正文和操作区的留白只由当前平台决定，不向业务暴露布局细节。
  @protected
  Widget buildDialog({
    required Style style,
    Style titleStyle = _defaultTitleStyle,
    Style? bodyStyle,
    EdgeInsets padding = .zero,
    double? footerInset,
  }) {
    final Dialog(:title, :child, :footer, :dismissible) = widget;
    final EdgeInsets headingInsets = titleStyle.padding?.resolve(Directionality.of(context)) ?? .zero;
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(16);
    final field = math.max(56.0, scaler.scale(24) + 20);
    final titleHeight = titleStyle.lineHeight ?? 1.4;
    final titleSize = titleStyle.fontSize ?? 16;
    final titleLine = scaler.scale(titleSize) * titleHeight + headingInsets.top;

    /// 仅在标题可能占满剩余空间时排版测量，给正文留出一行输入框及顶部留白。
    bool fitsTitle(BuildContext context, String label, BoxConstraints box) {
      final room = box.maxHeight - field - padding.top - headingInsets.vertical;
      if (room <= 0) return false;
      if (room >= label.length * scaler.scale(titleSize) * titleHeight) return true;
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: Div.of(context).textStyle
              .copyWith(fontSize: titleSize, fontWeight: titleStyle.fontWeight, height: titleHeight),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: (box.maxWidth - headingInsets.horizontal).clamp(0.0, double.infinity));
      final fits = painter.height <= room;
      painter.dispose();
      return fits;
    }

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
      final inline = label is String && child is! Scroll && !fitsTitle(context, label, box);
      final heading = label is Widget
          ? label
          : Div(
              semantics: const .new(header: true),
              style: inline ? titleStyle.copyWith(padding: EdgeInsets.only(bottom: padding.top)) : titleStyle,
              child: label,
            );
      final body = child is Scroll
          ? child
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
                      Div(key: const .new('dialog-body'), child: child),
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
        style: style,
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
            final action = footer is PreferredSizeWidget ? math.max(base, footer.preferredSize.height + 8) : base;
            final height = framed ? math.max(box.maxHeight, reserve + action) : box.maxHeight;
            final panel = Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [
                Flexible(
                  child: Div(
                    style: .new(maxHeight: height > box.maxHeight ? math.max(reserve, box.maxHeight - base) : height),
                    child: title == null && child is Scroll
                        ? scrollBody(child)
                        : LayoutBuilder(builder: (context, box) => content(context, box, minimum)),
                  ),
                ),
                if (footer != null)
                  _bounded(
                    Padding(
                      // 一个操作区和两行输入框都放不下时，让出纵向空间，不缩小按钮。
                      padding: .symmetric(horizontal: 8, vertical: inset),
                      child: footer,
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

  /// 操作按钮换行或自定义标题过大时允许局部滚动，不能让它们挤掉整个正文。
  static Widget _bounded(Widget content, double height, {bool end = false}) => Div(
    style: .new(maxHeight: height),
    child: _revealOnResize(Scroll(reverse: end, dragStartBehavior: .down, children: [content])),
  );
}

/// 面板和遮罩共用进度，进出只改变透明度，不引入位移或缩放。
class _DialogRoute<T>({
  required final CapturedThemes themes,
  required final TextDirection textDirection,
  required final WidgetBuilder builder,
  @override required final bool barrierDismissible,
  @override required final Color barrierColor,
  @override required final String barrierLabel,
  required final bool ignoreModalPointer,
  required final AlignmentGeometry alignment,
  required final EdgeInsetsGeometry insetPadding,
  required final BoxConstraints? constraints,
  required final double Function(Size)? maxWidth,
  @override required final Duration transitionDuration,
  required final Curve curve,
  required final Curve reverseCurve,
  super.settings,
}) extends PopupRoute<T> {
  this : super(traversalEdgeBehavior: .closedLoop);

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
  Widget buildPage(BuildContext context, animation, secondaryAnimation) {
    final bounds = constraints ?? BoxConstraints(maxWidth: maxWidth?.call(MediaQuery.sizeOf(context)) ?? 560);
    final vars = StyleContext(context);
    final bg = vars.getVar<Color>(Tokens.currentBgColor) ?? vars.getVar<Color>(Tokens.bgColor);
    return themes.wrap(
      Directionality(
        textDirection: textDirection,
        child: PopScope<T>(
          canPop: barrierDismissible,
          child: SafeArea(
            child: Div(
              semantics: const .new(explicitChildNodes: true, properties: .new(scopesRoute: true)),
              style: .new(
                alignment: alignment,
                direction: textDirection,
                padding: MediaQuery.viewInsetsOf(context) + insetPadding.resolve(textDirection),
              ),
              // 面板和透明区域共享命中边界，路由只向内容传递静止时的合成色。
              child: Div(
                style: .new(
                  bgColor: _transparentHitColor,
                  minWidth: bounds.minWidth,
                  maxWidth: bounds.hasBoundedWidth ? bounds.maxWidth : null,
                  minHeight: bounds.minHeight,
                  maxHeight: bounds.hasBoundedHeight ? bounds.maxHeight : null,
                  vars: bg == null ? null : {Tokens.currentBgColor: Color.alphaBlend(barrierColor, bg)},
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
    );
  }

  @override
  Widget buildTransitions(BuildContext context, animation, secondaryAnimation, Widget child) => FadeTransition(
    // 不使用会保留初始方向的 CurvedAnimation，中途关闭也立即切换退出曲线。
    opacity: animation.drive(CurveTween(curve: animation.status == .reverse ? reverseCurve : curve)),
    child: child,
  );
}
