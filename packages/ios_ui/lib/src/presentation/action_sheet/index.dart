import 'package:core_widgets/base_widgets.dart' show Button, Dialog, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../components/skin/glass.dart';
import '../../components/skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

typedef _ActionSheetSkin = ({
  double inset,
  double opacity,
  double radius,
  List<BoxShadow>? shadow,
  bool accentActions,
  double fontSize,
});

extension on ControlSkin {
  _ActionSheetSkin get _actions => liquid ? _ios26 : _ios18;
}

/// 一项有类型的菜单操作。取消使用 null 表示，不占用业务值。
class CupertinoActionSheetAction<T extends Object> {
  /// 默认操作加粗，危险操作使用红色。disabled 为真时不能选中。
  const CupertinoActionSheetAction({
    required this.value,
    required this.child,
    this.isDefaultAction = false,
    this.isDestructiveAction = false,
    this.disabled = false,
    this.semanticLabel,
  });

  /// 选中时交给调用方的业务值。
  final T value;

  /// 操作名称或自定义内容。
  final Object child;

  /// 分别表示建议操作、危险操作和不可用状态。
  final bool isDefaultAction, isDestructiveAction, disabled;

  /// 自定义内容没有文字时使用的本地化读屏名称。
  final String? semanticLabel;
}

/// 底部操作菜单。用 [show] 以模态路由展示，或自行挂载并处理选择与取消。
/// 短菜单可直接按住滑选，长菜单先长按再滑动，普通拖动仍滚动内容。
class CupertinoActionSheet<T extends Object> extends StatefulWidget {
  /// 手动挂载时不操作导航栈。未提供 [onCancel] 时不显示独立取消区。
  const CupertinoActionSheet({
    super.key,
    this.title,
    this.message,
    required this.actions,
    required this.onSelected,
    this.onCancel,
    this.cancelLabel = '取消',
  });

  /// 可选的标题和操作说明，随菜单项一起滚动。
  final Object? title, message;

  /// 按显示顺序提供的操作，至少一项。
  final List<CupertinoActionSheetAction<T>> actions;

  /// 选中可用项时收到对应的业务值。
  final ValueChanged<T> onSelected;

  /// 点击取消按钮时调用。
  final VoidCallback? onCancel;

  /// 独立取消按钮的文字。
  final String cancelLabel;

  /// 在底部弹出菜单，返回用户选择的值。取消、点击遮罩或系统返回时得到 null。
  ///
  /// dismissible 只控制遮罩和系统返回，不影响取消按钮。
  /// 默认使用最近的导航器，保留调用处的 iOS 预设和排版方向。
  static Future<T?> show<T extends Object>(
    BuildContext context, {
    Object? title,
    Object? message,
    required List<CupertinoActionSheetAction<T>> actions,
    String cancelLabel = '取消',
    bool dismissible = true,
    bool useRootNavigator = false,
  }) {
    final appearance = ControlSkin.of(context)._actions;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Dialog.show<T>(
      context,
      alignment: .bottomCenter,
      constraints: const .new(maxWidth: 480),
      insetPadding: .all(appearance.inset),
      duration: reduce ? .zero : const .new(milliseconds: 260),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
      modalColor: const .new(0x66000000),
      barrierLabel: cancelLabel,
      dismissible: dismissible,
      useRootNavigator: useRootNavigator,
      builder: (context) {
        final route = ModalRoute.of(context)!;
        // 防止快速连点在反向动画期间误退下面的页面。
        void finish(T? value) {
          if (route.isCurrent) Navigator.of(context).pop<T>(value);
        }

        final panel = CupertinoActionSheet<T>(
          title: title,
          message: message,
          actions: actions,
          onSelected: finish,
          onCancel: () => finish(null),
          cancelLabel: cancelLabel,
        );
        if (reduce) return panel;
        return SlideTransition(
          position: route.animation!
              .drive(CurveTween(curve: Curves.easeOutCubic))
              .drive(Tween<Offset>(begin: const .new(0, 1), end: .zero)),
          child: panel,
        );
      },
    );
  }

  @override
  State<CupertinoActionSheet<T>> createState() => _SheetState<T>();
}

class _SheetState<T extends Object> extends State<CupertinoActionSheet<T>> {
  final _scroll = GlobalKey<ScrollState>();
  final _compactScroll = GlobalKey<ScrollState>();

  @override
  Widget build(BuildContext context) {
    final actions = widget.actions;
    final title = widget.title;
    final message = widget.message;
    assert(actions.isNotEmpty, 'CupertinoActionSheet 至少需要一个操作。');
    final appearance = ControlSkin.of(context)._actions;
    final vars = Div.of(context);
    final dark = vars.isDark;
    final contrast = MediaQuery.highContrastOf(context);
    final ink = vars.textColor;
    final accent = vars.primary;
    final danger = Color(dark ? 0xffff453a : 0xffff3b30);
    final surface = Color(dark ? 0xff28282b : 0xfff9f9fb);
    final group = Style(
      width: '100%',
      clipBehavior: .antiAlias,
      bgColor: contrast ? surface : surface.withValues(alpha: appearance.opacity),
      borderRadius: .circular(appearance.radius),
      backdropFilter: contrast ? null : GlassSurface.fallback,
      boxShadow: contrast ? null : appearance.shadow,
    );
    final separator = Div(
      style: .new(
        width: '100%',
        height: .5,
        bgColor: ink.withValues(alpha: contrast ? .45 : .18),
      ),
    );
    final option = Style(
      width: '100%',
      heightFactor: 1,
      alignment: .center,
      minHeight: 54,
      padding: const .symmetric(horizontal: 14, vertical: 12),
      color: appearance.accentActions ? accent : ink,
      fontSize: appearance.fontSize,
      fontWeight: .w400,
      textAlign: .center,
      cursor: SystemMouseCursors.click,
      onTap: .new(bgColor: ink.withValues(alpha: .12)),
      onDisabled: const .new(opacity: .38, cursor: SystemMouseCursors.basic),
      onFocusVisible: .new(outline: .new(outlineColor: accent, outlineWidth: 2, outlineOffset: -2)),
    );
    Widget optionButton(CupertinoActionSheetAction<T> action) {
      final activation = Button.wrapEvent(onTap: (_) => widget.onSelected(action.value));
      return Div(
        disabled: action.disabled,
        event: activation,
        semantics: Button.wrapSemantics(
          disabled: action.disabled,
          label: action.semanticLabel,
          onTap: activation?.onTap,
        ),
        style: option.copyWith(
          color: action.isDestructiveAction ? danger : option.color,
          fontWeight: action.isDefaultAction ? FontWeight.w600 : FontWeight.w400,
        ),
        child: action.child,
      );
    }

    final content = Div(
      style: group,
      child: Scroll(
        key: _scroll,
        primary: false,
        children: [
          if (title != null || message != null) ...[
            Div(
              style: .new(
                width: '100%',
                padding: const .all(15),
                fontSize: 13,
                textAlign: .center,
                color: ink.withValues(alpha: contrast ? 1 : .62),
              ),
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                spacing: 4,
                children: [
                  if (title != null)
                    Div(
                      semantics: const .new(header: true),
                      style: const .new(fontWeight: .w600),
                      child: title,
                    ),
                  if (message != null) Div(child: message),
                ],
              ),
            ),
            separator,
          ],
          for (final (index, action) in actions.indexed) ...[
            if (index != 0) separator,
            TouchAction(enabled: !action.disabled, child: optionButton(action)),
          ],
        ],
      ),
    );
    final onCancel = widget.onCancel;
    if (onCancel == null) return TouchActionScope(scrollKey: _scroll, child: content);
    final cancelEvent = Button.wrapEvent(onTap: (_) => onCancel());
    final cancel = Div(
      style: group,
      child: TouchAction(
        child: Div(
          event: cancelEvent,
          semantics: Button.wrapSemantics(onTap: cancelEvent?.onTap),
          style: option.copyWith(fontWeight: FontWeight.w600),
          child: widget.cancelLabel,
        ),
      ),
    );
    // 常规高度只滚动操作区。横屏键盘或大字挤压时，允许整张菜单滚动到取消按钮。
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 110 + MediaQuery.textScalerOf(context).scale(20) * 2;
        // 只让实际有行程的视口仲裁滑选，避免横屏滚动时误触菜单命令。
        return TouchActionScope(
          scrollKey: compact ? _compactScroll : _scroll,
          child: compact
              ? Scroll(key: _compactScroll, primary: false, spacing: 8, children: [content, cancel])
              : Column(
                  mainAxisSize: .min,
                  spacing: 8,
                  children: [
                    Flexible(child: content),
                    cancel,
                  ],
                ),
        );
      },
    );
  }
}
