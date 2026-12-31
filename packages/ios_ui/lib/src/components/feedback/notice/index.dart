import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Notice, NoticeController, OverlayTransition, Scaffold;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../basic/button/index.dart';
import '../../skin/glass.dart';
import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

typedef _NoticeSkin = ({
  double bannerOpacity,
  double bannerRadius,
  List<BoxShadow> bannerShadow,
  double toastRadius,
  Filter? toastFilter,
});

const _shadow = <BoxShadow>[.new(color: .new(0x24000000), blurRadius: 14, offset: .new(0, 4))];

extension on ControlSkin {
  _NoticeSkin get _notice => liquid ? _ios26 : _ios18;
}

/// 应用内非模态通知。可以放进页面，也能通过 [show] 从顶部滑入，向上扫走。
///
/// 不请求系统通知权限，不跨应用展示。要在页面关闭时撤销通知，可保存返回的 NoticeController。
class CupertinoBanner extends StatelessWidget {
  /// 行内展示时不创建计时器，是否移除由 [onDismiss] 决定。
  const CupertinoBanner({
    super.key,
    required this.title,
    this.message,
    this.leading,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.dismissLabel = '关闭',
    this.style,
  }) : assert((actionLabel == null) == (onAction == null));

  /// 主标题、正文和可选前缀。
  final Object title;
  final Object? message;
  final Widget? leading;

  /// 操作名称和回调应成对提供。
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 关闭图标的回调和读屏名称。
  final VoidCallback? onDismiss;
  final String dismissLabel;

  /// 自定义卡片样式。
  final Style? style;

  /// 同组的新通知收起旧通知。时长为零时常驻；辅助导航启用时不自动关闭带操作的通知。
  ///
  /// [onAction] 至多调用一次，先发起关闭再执行。关闭按钮、滑动和超时不会调用它。
  static NoticeController show(
    BuildContext context, {
    required Object title,
    Object? message,
    Widget? leading,
    String? actionLabel,
    VoidCallback? onAction,
    String dismissLabel = '关闭',
    Duration duration = const .new(seconds: 4),
    Object group = CupertinoBanner,
    bool rootOverlay = true,
    Style? style,
  }) {
    assert((actionLabel == null) == (onAction == null));
    final pinned = onAction != null && MediaQuery.accessibleNavigationOf(context);
    return Notice.show(
      context,
      group: group,
      duration: pinned ? .zero : duration,
      rootOverlay: rootOverlay,
      builder: (context, notice) => SafeArea(
        child: Padding(
          padding: const .fromLTRB(12, 8, 12, 0),
          child: Div(
            style: const .new(alignment: .topCenter),
            child: OverlayTransition(
              duration: MediaQuery.disableAnimationsOf(context) ? .zero : const .new(milliseconds: 320),
              reverseDuration: MediaQuery.disableAnimationsOf(context) ? .zero : const .new(milliseconds: 190),
              builder: (_, animation) => _BannerGesture(
                animation: animation,
                notice: notice,
                child: CupertinoBanner(
                  title: title,
                  message: message,
                  leading: leading,
                  actionLabel: actionLabel,
                  style: style,
                  onAction: onAction == null
                      ? null
                      : () {
                          if (notice.isClosing || notice.isClosed) return;
                          notice.close();
                          onAction();
                        },
                  dismissLabel: dismissLabel,
                  onDismiss: notice.close,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _close = Icon.svg(
    '<svg viewBox="0 0 20 20"><path d="m5 5 10 10m0-10L5 15" fill="none" stroke="currentColor" '
    'stroke-width="2" stroke-linecap="round"/></svg>',
  );

  @override
  Widget build(BuildContext context) {
    final appearance = ControlSkin.of(context)._notice;
    final vars = Div.of(context);
    final high = MediaQuery.highContrastOf(context);
    final surface = Color(vars.isDark ? 0xff303033 : 0xfff8f8fb);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Div(
      semantics: .new(container: true, properties: .new(liveRegion: true, onDismiss: onDismiss)),
      style: Style(
        width: '100%',
        maxWidth: 480,
        minHeight: 60,
        padding: const .fromLTRB(16, 10, 8, 10),
        bgColor: high ? surface : surface.withValues(alpha: appearance.bannerOpacity),
        color: vars.textColor,
        iconColor: vars.primary,
        iconSize: 28,
        backdropFilter: high ? null : GlassSurface.fallback,
        borderRadius: .circular(appearance.bannerRadius),
        boxShadow: high ? _shadow : appearance.bannerShadow,
      ).merge(style),
      child: Row(
        spacing: 8,
        children: [
          ?leading,
          Expanded(
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              spacing: 3,
              children: [
                Div(
                  style: const .new(fontSize: 16, fontWeight: .w600, maxLines: 2, textOverflow: .ellipsis),
                  child: title,
                ),
                if (message != null)
                  Div(
                    style: .new(fontSize: 14, color: secondary, maxLines: 3, textOverflow: .ellipsis),
                    child: message,
                  ),
                if (onAction != null)
                  CupertinoButton(
                    onTap: (_) => onAction!(),
                    style: .new(color: vars.primary, padding: const .symmetric(horizontal: 12), fontSize: 15),
                    child: actionLabel!,
                  ),
              ],
            ),
          ),
          if (onDismiss != null)
            Div(
              semantics: .new(container: true, label: dismissLabel, button: true, onTap: onDismiss),
              event: .new(
                behavior: .opaque,
                config: const .new(keyboardActivation: .button),
                onTap: (_) => onDismiss!(),
              ),
              style: .new(
                width: 44,
                height: 44,
                borderRadius: .circular(22),
                iconSize: 19,
                iconColor: secondary,
                alignment: .center,
                cursor: SystemMouseCursors.click,
                onTap: .new(bgColor: vars.textColor.withValues(alpha: .1)),
                onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
              ),
              child: _close,
            ),
        ],
      ),
    );
  }
}

/// 直接接管 Notice 的退场进度，取消和回弹都从松手位置继续。
class _BannerGesture extends StatefulWidget {
  const _BannerGesture({required this.animation, required this.notice, required this.child});
  final AnimationController animation;
  final NoticeController notice;
  final Widget child;

  @override
  State<_BannerGesture> createState() => _BannerGestureState();
}

class _BannerGestureState extends State<_BannerGesture> {
  double? _origin;
  double _start = 0, _extent = 1;
  bool _interactive = false;

  double get _position => _interactive ? widget.animation.value : Curves.easeOutCubic.transform(widget.animation.value);

  bool get _active => !widget.notice.isClosing && !widget.notice.isClosed;

  void _update(double y) {
    if (_origin == null || !_active) return;
    widget.animation.value = (_start + (y - _origin!) / _extent).clamp(0, 1);
  }

  void _end({double speed = 0, bool cancel = false}) {
    if (_origin == null || !_active) return;
    _origin = null;
    if (!cancel && (speed < -360 || speed < 360 && widget.animation.value < .62)) {
      widget.notice.close();
    } else {
      widget.animation.animateTo(1, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final panel = Div(
      event: .new(
        behavior: .opaque,
        config: .touchDrag,
        onDragDown: (event) {
          if (_origin != null) return;
          _start = event.globalY;
        },
        onVerticalDragStart: (event) {
          if (!_active || event.dragDirection != .up || !event.eagerGesture(cancelSelfTap: true)) return;
          _origin = _start;
          _start = _position;
          _interactive = true;
          _extent = math.max(44.0, context.size!.height * 1.6);
          _update(event.globalY);
        },
        onVerticalDragUpdate: (event) => _update(event.globalY),
        onVerticalDragEnd: (event) => _end(speed: event.primaryVelocity ?? 0),
        onVerticalDragCancel: (_) => _end(cancel: true),
      ),
      child: widget.child,
    );
    if (reduce) return FadeTransition(opacity: widget.animation, child: panel);
    return AnimatedBuilder(
      animation: widget.animation,
      child: panel,
      builder: (context, child) => FractionalTranslation(translation: .new(0, (_position - 1) * 1.6), child: child),
    );
  }
}

/// 不拦截点击的底部轻提示。需要用户做选择时应改用 CupertinoBanner。
class CupertinoToast extends StatelessWidget {
  /// 简短的状态文字，可配合前缀图标。
  const CupertinoToast({super.key, required this.message, this.icon});

  /// 提示文字、可选前缀。
  final String message;
  final Widget? icon;

  /// 展示在同一 Overlay 的底栏、安全区和键盘上方；相同分组会替换上一条提示。
  static NoticeController show(
    BuildContext context, {
    required String message,
    Widget? icon,
    Duration duration = const .new(seconds: 2),
    Object group = CupertinoToast,
    bool rootOverlay = true,
  }) => Notice.show(
    context,
    group: group,
    duration: duration,
    rootOverlay: rootOverlay,
    ignorePointer: true,
    builder: (context, notice) {
      final safe = MediaQuery.paddingOf(context);
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      final reduce = MediaQuery.disableAnimationsOf(context);
      return ValueListenableBuilder<double>(
        valueListenable: Scaffold.footerHeightOf(notice.overlay),
        builder: (_, footer, child) => Padding(
          padding: .only(left: safe.left, right: safe.right, bottom: math.max(footer, math.max(safe.bottom, keyboard))),
          child: child,
        ),
        child: notice.bottom(
          inset: 12,
          child: Padding(
            padding: const .all(12),
            child: OverlayTransition(
              duration: reduce ? .zero : const .new(milliseconds: 200),
              builder: (_, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: animation.drive(Tween<double>(begin: .94, end: 1)),
                  child: CupertinoToast(message: message, icon: icon),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final appearance = ControlSkin.of(context)._notice;
    final high = MediaQuery.highContrastOf(context);
    return Div(
      semantics: const .new(container: true, properties: .new(liveRegion: true)),
      style: .new(
        maxWidth: 360,
        minHeight: 40,
        padding: const .symmetric(horizontal: 18, vertical: 11),
        bgColor: high ? vars.textColor : vars.textColor.withValues(alpha: .84),
        color: vars.bgColor,
        iconColor: vars.bgColor,
        iconSize: 19,
        fontWeight: .w500,
        fontSize: 15,
        backdropFilter: high ? null : appearance.toastFilter,
        borderRadius: .circular(appearance.toastRadius),
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 7,
        children: [
          ?icon,
          Flexible(
            child: Div(
              style: const .new(maxLines: 3, textOverflow: .ellipsis),
              child: message,
            ),
          ),
        ],
      ),
    );
  }
}
