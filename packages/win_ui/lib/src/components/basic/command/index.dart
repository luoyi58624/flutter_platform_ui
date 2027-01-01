import 'package:core_widgets/base_widgets.dart' as base show Button, Tooltip, TooltipState, TooltipThemeData;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/style.dart' as core show Border, Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';
import '../symbol/index.dart';

/// 保留系统提示与目标之间的短距离和细边框。
class WinTooltipState extends base.TooltipState {
  @override
  double get spacing => widget.spacing ?? 5;

  @override
  base.TooltipThemeData get themeData {
    final skin = ControlSkin.of(context);
    return base.TooltipThemeData(style: skin._tip, arrow: false).merge(super.themeData);
  }
}

/// 工具栏、标题栏与导航栏使用的平面命令按钮。未提供 [onPressed] 时禁用。
///
/// [child] 接受文字、IconData 或自定义组件。事件和键盘按压沿用基础按钮的事件配置。
/// [selected] 是持久选中态，不替换按钮或其焦点。可通过 [style] 的 onSelected 覆盖。
class const WinCommandButton({
  super.key,
  required final Object child,
  final VoidCallback? onPressed,
  final String? tooltip,
  final String? semanticLabel,
  final bool selected = false,
  final FocusNode? focusNode,
  final core.Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    // 日历、任务栏会接管整个背景（包括透明背景），不能用工具栏默认选中色再盖一层。
    final ownFill = style?.bgColor != null || style?.onSelected?.bgColor != null;
    final appearance = core.Style(
      options: style?.borderRadius == null && style?.boxShadow == null ? skin.lines : null,
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      padding: style?.width == null ? const .symmetric(horizontal: 8) : .zero,
      color: skin.ink,
      iconColor: skin.ink,
      iconSize: 16,
      fontSize: 13,
      lineHeight: 1.25,
      userSelect: .none,
      cursor: SystemMouseCursors.basic,
      onHover: .new(bgColor: .new(skin.dark ? 0x22ffffff : 0x18000000)),
      onTap: .new(bgColor: .new(skin.dark ? 0x3dffffff : 0x30000000)),
      onSelected: ownFill
          ? null
          : .new(
              bgColor: .new(skin.dark ? 0xff214865 : 0xffcce8ff),
              onHover: .new(bgColor: style?.onHover?.bgColor ?? .new(skin.dark ? 0xff2d567a : 0xffb9dcfa)),
              onTap: .new(bgColor: style?.onTap?.bgColor ?? .new(skin.dark ? 0xff355f81 : 0xffa6d2f5)),
            ),
      onDisabled: const .new(opacity: .42),
      onFocusVisible: .new(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
    ).merge(style);
    // 语义系统可能保留旧命令；触发时只读这个挂载位置的最新声明。
    final event = base.Button.wrapEvent(
      onTap: onPressed == null
          ? null
          : (_) {
              if (context.mounted) (context.widget as WinCommandButton).onPressed?.call();
            },
    );
    final button = Div(
      selected: selected,
      disabled: onPressed == null,
      event: event,
      semantics: base.Button.wrapSemantics(
        disabled: onPressed == null,
        label: semanticLabel ?? (child is! String ? tooltip : null),
        selected: selected ? true : null,
        onTap: event?.onTap,
      ),
      focusNode: focusNode,
      style: appearance,
      child: child,
    );
    return tooltip == null ? button : base.Tooltip(message: tooltip!, child: button);
  }
}

/// Windows 任务对话框中带说明的命令链接。标题、图标、说明共用一个焦点与点击区域。
///
/// 与工具栏的 [WinCommandButton] 不同，它铺满可用宽度、随文本换行增高，
/// 未提供 [leading] 时使用系统箭头。未提供 [onPressed] 则禁用。
class const WinCommandLink({
  super.key,
  required final String title,

  /// 标题下方可换行的补充说明。
  this._note,

  /// 用自己的前缀替换默认方向箭头。
  this._leading,
  final VoidCallback? onPressed,
  final bool autofocus = false,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  final String? _note;
  final Widget? _leading;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final event = base.Button.wrapEvent(
      onTap: onPressed == null
          ? null
          : (_) {
              if (context.mounted) (context.widget as WinCommandLink).onPressed?.call();
            },
    );
    final (style, content) = _layout(context, skin);
    return Div(
      autofocus: autofocus,
      focusNode: focusNode,
      disabled: onPressed == null,
      event: event,
      semantics: base.Button.wrapSemantics(
        disabled: onPressed == null,
        label: _note == null ? title : '$title，$_note',
        onTap: event?.onTap,
      ),
      style: style,
      child: ExcludeSemantics(child: content),
    );
  }

  /// 标题和说明同属整行的键盘、读屏入口，不给说明另建焦点。
  Widget _text(core.Style heading, core.Style caption, {double gap = 3}) => Flexible(
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      spacing: gap,
      children: [
        Text(title, style: heading),
        if (_note != null) Text(_note, style: caption),
      ],
    ),
  );

  (core.Style, Widget) _layout(BuildContext context, ControlSkin skin) {
    final classic = skin.classic;
    final color = skin.contrast
        ? skin.ink
        : classic
        ? (skin.dark ? skin.link : const Color(0xff0078d7))
        : Color(skin.dark ? 0xff8fd2ff : 0xff003399);
    final frame = core.Border.all(borderColor: skin.contrast ? skin.ink : .new(skin.dark ? 0xff607a8c : 0xffb9d7fc));
    // 原生命令链接的边框按物理像素绘制；高分屏使用小号箭头，正文跟随系统字号。
    final dense = classic && MediaQuery.devicePixelRatioOf(context) >= 1.5;
    final style = core.Style(
      width: '100%',
      heightFactor: 1,
      alignment: AlignmentDirectional.centerStart,
      minHeight: 44,
      options: classic ? ControlSkin.nativeEdges : null,
      padding: classic
          ? .symmetric(horizontal: dense ? 5 : 6, vertical: dense ? 5 : 10)
          : const .symmetric(horizontal: 10, vertical: 8),
      border: const .all(borderColor: .new(0x00000000)),
      borderRadius: .circular(skin.aero ? 4 : (classic ? 0 : 1)),
      cursor: SystemMouseCursors.basic,
      userSelect: .none,
      onHover: .new(border: frame, bgColor: .new(skin.dark ? 0xff354857 : 0xffedf7ff)),
      onTap: .new(border: frame, bgColor: .new(skin.dark ? 0xff25435b : 0xffcce8ff)),
      onFocus: classic ? .new(border: frame) : null,
      onFocusVisible: skin.focus,
      onDisabled: const .new(opacity: .5),
    );
    final icon =
        _leading ??
        WinIcon(
          Directionality.of(context) == .rtl ? .back : .forward,
          size: classic ? (dense ? 15 : 20) : 18,
          color: classic || skin.contrast ? color : .new(skin.dark ? 0xff8fdf91 : 0xff378432),
        );
    return (
      style,
      Row(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        spacing: classic ? (dense ? 4 : 6) : 10,
        children: [
          Padding(
            padding: .only(top: dense ? 3 : 1),
            child: icon,
          ),
          _text(
            .new(color: color, fontSize: 16, lineHeight: 1.35),
            .new(color: classic ? color : skin.ink, fontSize: 12, lineHeight: 1.4),
            gap: classic ? 0 : 3,
          ),
        ],
      ),
    );
  }
}

/// 设置页的导航入口与任务命令共用激活、焦点和标题排版。窄栏容不下一列文字时隐藏图标。
class const WinNavigationTile({
  super.key,
  required super.title,
  required Widget icon,
  required super.onPressed,
  String? description,
  super.focusNode,
  super.autofocus,
}) extends WinCommandLink {
  this : super(note: description, leading: icon);

  @override
  (core.Style, Widget) _layout(BuildContext context, ControlSkin skin) {
    final edge = Color(skin.dark ? 0xff858585 : 0xffababab);
    final style = core.Style(
      width: '100%',
      heightFactor: 1,
      alignment: AlignmentDirectional.topStart,
      cursor: SystemMouseCursors.basic,
      userSelect: .none,
      border: const .all(borderColor: .new(0x00000000), borderWidth: 2),
      onHover: .new(border: .all(borderColor: edge, borderWidth: 2)),
      onTap: .new(bgColor: .new(skin.dark ? 0xff494949 : 0xffd7d7d7)),
      onDisabled: const .new(opacity: .44),
      onFocusVisible: skin.innerFocus,
    );
    final text = _text(
      .new(color: skin.ink, fontSize: 14, lineHeight: 1.4),
      .new(color: .new(skin.dark ? 0xffbcbcbc : 0xff666666), fontSize: 12, lineHeight: 1.45),
    );
    return (
      style,
      LayoutBuilder(
        builder: (_, box) {
          final compact = box.maxWidth < 218;
          return Padding(
            padding: EdgeInsetsDirectional.fromSTEB(compact ? 12 : 24, 20, 12, 14),
            child: Row(
              crossAxisAlignment: .start,
              spacing: compact ? 10 : 18,
              children: [
                if (box.maxWidth >= 140)
                  Div(
                    style: .new(width: 32, height: 32, iconSize: 32, iconColor: skin.accent, color: skin.accent),
                    child: _leading,
                  ),
                text,
              ],
            ),
          );
        },
      ),
    );
  }
}

extension on ControlSkin {
  core.Style get _tip => .new(
    options: classic ? ControlSkin.nativeEdges : null,
    padding: const .symmetric(horizontal: 6, vertical: 3),
    bgColor: .new(
      dark
          ? 0xff303030
          : aero
          ? 0xffffffec
          : 0xfff9f9f9,
    ),
    color: ink,
    fontSize: 12,
    lineHeight: 1.3,
    borderRadius: .zero,
    border: .all(borderColor: edge),
  );
}
