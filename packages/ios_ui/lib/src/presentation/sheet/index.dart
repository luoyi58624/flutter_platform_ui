import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/animation.dart' as flutter show Animation;

import '../../app/index.dart';
import '../../components/skin/glass.dart';

part 'drag.dart';

/// Sheet 可以停靠的高度。比例以最大可用高度为基准，不包含键盘。
enum CupertinoSheetDetent {
  /// 半高，保留上一页的上下文。
  medium(.5),

  /// 接近全屏，仍露出后方卡片的上缘。
  large(1);

  const CupertinoSheetDetent(this.fraction);

  /// 占完整面板的比例。
  final double fraction;
}

/// 从底部展开的模态页面。与操作菜单不同，正文可以是一张表单、一段列表或自定义页面。
abstract final class CupertinoSheet {
  /// 展示页面，显式 pop 的结果原样返回，下拉、点遮罩或系统返回得到 null。
  ///
  /// 默认推入最近的导航器。跨越局部导航器时可以用 useRootNavigator；
  /// 无论在哪层打开，都会保留触发处的预设和排版方向。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    Set<CupertinoSheetDetent> detents = const {.large},
    CupertinoSheetDetent? initialDetent,
    ValueChanged<CupertinoSheetDetent>? onDetentChanged,
    double topGap = .08,
    bool enableDrag = true,
    bool dismissible = true,
    bool showDragHandle = true,
    bool useRootNavigator = false,
    String barrierLabel = '关闭',
    String dragHandleLabel = '调整面板高度',
    Style? style,
    RouteSettings? settings,
  }) {
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    return navigator.push<T>(
      CupertinoSheetRoute<T>(
        settings: settings,
        builder: builder,
        detents: detents,
        initialDetent: initialDetent,
        onDetentChanged: onDetentChanged,
        topGap: topGap,
        enableDrag: enableDrag,
        dismissible: dismissible,
        showDragHandle: showDragHandle,
        barrierLabel: barrierLabel,
        dragHandleLabel: dragHandleLabel,
        style: style,
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        textDirection: Directionality.of(context),
        reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) == true,
      ),
    );
  }

  /// 获取最近的 Sheet 路由。可在面板正文内调用 snapTo 切换停靠位置。
  static CupertinoSheetRoute<dynamic> of(BuildContext context) {
    final host = context.getInheritedWidgetOfExactType<_SheetHost>();
    if (host == null) throw FlutterError('当前上下文不在 CupertinoSheet 中。');
    return host.route;
  }

  /// 即使正文里还有独立的 Navigator，也只关闭最近的 Sheet。
  static void pop<T>(BuildContext context, [T? result]) {
    final route = of(context);
    if (route.isCurrent) route.navigator!.pop<T>(result);
  }
}

/// 可直接推入 Navigator 的半屏或全高面板。上一页通过 delegatedTransition 实时退到后方，
/// 不截图、不复制页面，也不要求上一页手动安装过渡组件。
class CupertinoSheetRoute<T> extends PageRoute<T> {
  /// 指定可停靠高度和面板正文。一般通过 [CupertinoSheet.show] 自动捕获主题。
  CupertinoSheetRoute({
    required this.builder,
    super.settings,
    Set<CupertinoSheetDetent> detents = const {.large},
    CupertinoSheetDetent? initialDetent,
    this.onDetentChanged,
    this.topGap = .08,
    this.enableDrag = true,
    bool dismissible = true,
    this.showDragHandle = true,
    this.barrierLabel = '关闭',
    this.dragHandleLabel = '调整面板高度',
    this.style,
    this.themes,
    this.textDirection,
    this.reduceMotion = false,
  }) : detents = .unmodifiable(detents),
       _detent = initialDetent ?? (detents.contains(CupertinoSheetDetent.medium) ? .medium : .large),
       super(
         barrierDismissible: dismissible,
         allowSnapshotting: false,
         fullscreenDialog: true,
         traversalEdgeBehavior: .closedLoop,
       ) {
    if (!detents.contains(_detent)) throw ArgumentError('detents 不能为空，且必须包含初始档位。');
    if (!topGap.isFinite || topGap < 0 || topGap > .9) throw ArgumentError.value(topGap, 'topGap');
  }

  /// 面板正文；推荐使用 core_widgets 的 Scroll，以便在列表边缘连续交接拖动。
  final WidgetBuilder builder;

  /// 可用档位。没有指定初始值时，从最小档位打开。
  final Set<CupertinoSheetDetent> detents;

  /// 档位改变时通知一次；手指移动途中不触发。
  final ValueChanged<CupertinoSheetDetent>? onDetentChanged;

  /// 展开时顶部留白与视口高度的比值，范围为 0 到 0.9。仍会避开状态栏。
  final double topGap;

  /// 是否允许纵向拖动。dismissible 为 false 时仍可调整高度，但不会拖动退出。
  final bool enableDrag;

  /// 是否显示顶部抓手。多档时轻点抓手也能切换高度。
  final bool showDragHandle;

  /// 抓手读屏名称。
  final String dragHandleLabel;

  /// 覆盖面板背景、圆角等局部外观。
  final Style? style;

  /// 从发起位置捕获的主题与排版方向，直接创建路由时默认继承导航器环境。
  final CapturedThemes? themes;

  /// 可选的局部排版方向。
  final TextDirection? textDirection;

  /// 省略进出和吸附动画；手动拖动仍与手指同步。
  final bool reduceMotion;

  @override
  final String barrierLabel;

  @override
  Color get barrierColor => const .new(0x55000000);

  @override
  bool get opaque => false;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => reduceMotion ? .zero : const .new(milliseconds: 390);

  @override
  Duration get reverseTransitionDuration => reduceMotion ? .zero : const .new(milliseconds: 290);

  /// 最近一次确定的停靠位置，拖动中的预览不改变它。
  CupertinoSheetDetent get currentDetent => _detent;
  CupertinoSheetDetent _detent;
  late final AnimationController _extent;
  late final _drag = _SheetDrag(this);

  @override
  void install() {
    super.install();
    _extent = .new(vsync: navigator!, value: _detent.fraction);
  }

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  /// 将面板吸附到指定高度。无效档位会直接报错，不会让面板停在半路。
  void snapTo(CupertinoSheetDetent target) {
    if (!detents.contains(target)) throw ArgumentError.value(target, 'target', '未配置的停靠位置');
    if (!isCurrent) return;
    final changed = _detent != target;
    _detent = target;
    _extent.animateTo(
      target.fraction,
      duration: reduceMotion ? .zero : const .new(milliseconds: 275),
      curve: Curves.easeOutCubic,
    );
    if (changed) onDetentChanged?.call(target);
  }

  /// Sheet 自身、后方页面与遮罩共享同一进度，不在拖动结束时切换到另一套坐标。
  double _progress(double value) => Curves.easeOutCubic.transform(value) * _extent.value;

  @override
  DelegatedTransitionBuilder get delegatedTransition => _behind;

  Widget _behind(BuildContext context, _, flutter.Animation<double> secondary, bool allowSnapshotting, Widget? child) {
    final stacked = ModalRoute.of(context) is CupertinoSheetRoute;
    final color = Div.of(context).bgColor;
    return AnimatedBuilder(
      animation: _extent,
      child: child,
      builder: (context, page) => LayoutBuilder(
        builder: (_, constraints) {
          final progress = _progress(secondary.value);
          final height = constraints.maxHeight;
          final gap = _gap(context, height);
          final dy = stacked ? -math.min(12.0, gap * .45) : math.max(0.0, gap - 12);
          final card = FractionalTranslation(
            translation: .new(0, height == 0 ? 0 : dy * progress / height),
            child: ScaleTransition(
              scale: AlwaysStoppedAnimation(1 - .08 * progress),
              alignment: .topCenter,
              child: Div(
                style: .new(
                  bgColor: stacked ? null : color,
                  borderRadius: .circular(22 * progress),
                  clipBehavior: .antiAlias,
                ),
                child: page,
              ),
            ),
          );
          if (stacked) return card;
          return Div(
            style: const .new(bgColor: .new(0xff000000)),
            child: card,
          );
        },
      ),
    );
  }

  double _gap(BuildContext context, double height) =>
      math.min(height * .9, math.max(height * topGap, MediaQuery.viewPaddingOf(context).top + 10));

  @override
  Widget buildModalBarrier() => AnimatedBuilder(
    animation: Listenable.merge([animation!, _extent]),
    builder: (_, _) => ModalBarrier(
      color: barrierColor.withValues(alpha: barrierColor.a * _progress(animation!.value)),
      dismissible: barrierDismissible,
      semanticsLabel: barrierLabel,
      onDismiss: () {
        if (isCurrent && barrierDismissible) navigator!.maybePop();
      },
    ),
  );

  @override
  Widget buildPage(BuildContext context, animation, secondaryAnimation) {
    return Directionality(
      textDirection: textDirection ?? Directionality.of(context),
      child: _SheetHost(
        route: this,
        child: PopScope<T>(
          canPop: barrierDismissible,
          child: Builder(builder: builder),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(BuildContext context, animation, secondaryAnimation, Widget child) {
    final frame = Builder(
      builder: (context) {
        final modern = CupertinoComponents.of(context).version == .ios26;
        final vars = Div.of(context);
        final media = MediaQuery.of(context);
        final glass = modern && !media.highContrast;
        final color = vars.isDark ? vars.cardColor : vars.bgColor;
        final sheet = _drag.wrap(
          SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, bounds) => Column(
                children: [
                  // 横屏出现键盘或用户显式指定窄档时，把剩余空间留给正文。
                  if (showDragHandle && bounds.maxHeight >= 60) _handle(context),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        );
        return LayoutBuilder(
          builder: (context, box) {
            final bottom = math.min(box.maxHeight, media.viewInsets.bottom);
            final available = box.maxHeight - bottom;
            final height = available - _gap(context, available);
            _drag.height = height;
            return AnimatedBuilder(
              animation: _extent,
              child: sheet,
              builder: (_, panel) {
                final fraction = _extent.value;
                final floating = modern ? (2 - fraction * 2).clamp(0.0, 1.0) : 0.0;
                final inset = math.max(math.min(10 * floating, box.maxWidth / 4), (box.maxWidth - 640) / 2);
                final radius = modern ? 30.0 : 14.0;
                final bottomRadius = radius * floating;
                final minimum = detents.contains(CupertinoSheetDetent.medium) ? .5 : 1.0;
                return Stack(
                  fit: .expand,
                  children: [
                    Positioned(
                      left: inset,
                      right: inset,
                      top: available - height * _progress(animation.value),
                      height: math.max(0, height * math.max(fraction, minimum) - floating * 10),
                      child: Div(
                        style: Style(
                          bgColor: glass ? color.withValues(alpha: .92) : color,
                          clipBehavior: .antiAlias,
                          borderRadius: .vertical(top: .circular(radius), bottom: .circular(bottomRadius)),
                          backdropFilter: glass ? GlassSurface.fallback : null,
                          boxShadow: glass ? GlassSurface.reflections : null,
                        ).merge(style),
                        child: MediaQuery(
                          data: media.removeViewInsets(removeBottom: true).removePadding(removeTop: true),
                          child: panel!,
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
    return themes?.wrap(frame) ?? frame;
  }

  /// 抓手可用键盘和读屏激活；单档时只作为视觉提示。
  Widget _handle(BuildContext context) {
    final toggle = detents.length > 1;
    void cycle() => snapTo(_detent == .medium ? .large : .medium);
    final handle = Center(
      child: Div(
        style: .new(
          width: 36,
          height: 5,
          borderRadius: .circular(3),
          bgColor: Div.of(context).textColor.withValues(alpha: MediaQuery.highContrastOf(context) ? .68 : .26),
        ),
      ),
    );
    return SizedBox(
      height: toggle ? 32 : 24,
      child: Div(
        event: toggle
            ? .new(
                config: const .new(keyboardActivation: .button),
                onTap: (_) => cycle(),
              )
            : null,
        semantics: toggle ? .new(button: true, label: dragHandleLabel, onTap: cycle) : null,
        child: handle,
      ),
    );
  }
}

class _SheetHost extends InheritedWidget {
  const _SheetHost({required this.route, required super.child});

  final CupertinoSheetRoute<dynamic> route;

  @override
  bool updateShouldNotify(_SheetHost oldWidget) => oldWidget.route != route;
}
