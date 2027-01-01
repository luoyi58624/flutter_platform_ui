import 'package:core_widgets/base_widgets.dart' show ListGroup, ListTile, ListTileState, TokenExt, Tokens, Divider;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

typedef _ListSkin = ({double titleSize, FontWeight titleWeight, bool secondaryTitle, double radius, double rowHeight});

extension on ControlSkin {
  _ListSkin get _list => liquid ? _ios26 : _ios18;
}

/// 设置列表的一组行，支持标题、说明和随阅读方向缩进的分隔线。
///
/// 不创建滚动视口。多组内容可放在同一个 Scroll 中。
class IosListSection extends StatelessWidget {
  /// 铺满可用宽度的平面列表。
  const IosListSection({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this._dividerInset = 16,
    this.style,
  }) : _inset = false,
       assert(_dividerInset >= 0);

  /// 带圆角和水平留白的设置分组。
  const IosListSection.insetGrouped({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this._dividerInset = 16,
    this.style,
  }) : _inset = true,
       assert(_dividerInset >= 0);

  final bool _inset;

  /// 按顺序排列的设置行。可传入 [ListTile] 或自定义组件。
  final List<Widget> children;

  /// 组标题和下方说明，可使用文字或组件。
  final Object? header, footer;

  /// 分隔线在阅读起始侧的留白。带前缀时可增大以对齐标题。
  final double _dividerInset;

  /// 覆盖列表卡面，标题和说明不受此样式影响。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final appearance = ControlSkin.of(context)._list;
    final vars = Div.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final ink = vars.textColor;
    final detail = ink.withValues(alpha: contrast ? .85 : .6);
    final card =
        style?.bgColor ??
        (vars.currentBgColor == vars.cardColor ? Color(vars.isDark ? 0xff2c2c2e : 0xffffffff) : vars.cardColor);
    return Padding(
      padding: .symmetric(horizontal: _inset ? 16 : 0),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (header != null)
            Div(
              semantics: const .new(header: true),
              style: .new(
                padding: const .fromLTRB(16, 8, 16, 6),
                fontSize: appearance.titleSize,
                fontWeight: appearance.titleWeight,
                color: appearance.secondaryTitle ? detail : ink,
              ),
              child: header,
            ),
          Div(
            style: Style(
              bgColor: card,
              vars: {Tokens.currentBgColor: card},
              borderRadius: _inset ? .circular(appearance.radius) : null,
              clipBehavior: .antiAlias,
            ).merge(style),
            child: ListGroup(
              divider: Padding(
                padding: EdgeInsetsDirectional.only(start: _dividerInset),
                child: const Divider(),
              ),
              children: children,
            ),
          ),
          if (footer != null)
            Div(
              style: .new(padding: const .fromLTRB(16, 6, 16, 8), fontSize: 13, color: detail),
              child: footer,
            ),
        ],
      ),
    );
  }
}

/// iOS 设置行把文字尾注放在弹性区内，保留导航箭头和末尾控件的操作空间。
class IosListTileState extends ListTileState {
  @override
  Widget build(BuildContext context) {
    final subtitle = widget.subtitle;
    final trailing = widget.trailing;
    final additionalInfo = trailing is String || trailing is num ? trailing : null;
    final title = widget.title;
    final onTap = widget.onTap;
    final disabled = widget.disabled;
    final appearance = ControlSkin.of(context)._list;
    final vars = Div.of(context);
    final ink = vars.textColor;
    final detail = ink.withValues(alpha: MediaQuery.highContrastOf(context) ? .85 : .58);
    final end = additionalInfo == null ? trailing : null;
    return buildListTile(
      spacing: 10,
      style: Style(
        minHeight: appearance.rowHeight,
        padding: .symmetric(horizontal: 16, vertical: subtitle == null ? 0 : 8),
        fontSize: 17,
        iconSize: 20,
        color: ink,
        cursor: onTap == null || disabled ? null : SystemMouseCursors.click,
        onSelected: .new(color: vars.primary),
        onTap: onTap == null ? null : .new(bgColor: ink.withValues(alpha: .12)),
        onDisabled: const .new(opacity: .42),
        onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
      ).merge(style),
      // 把说明放进 ListTile 已扣除前后缀的弹性区域。长文本先省略，不挤压行尾开关。
      title: additionalInfo == null
          ? title
          : Row(
              mainAxisAlignment: .spaceBetween,
              spacing: 6,
              children: [
                Expanded(child: Div(child: title)),
                Flexible(
                  child: Div(
                    style: .new(maxLines: 1, textOverflow: .ellipsis, fontSize: 16, color: detail),
                    child: additionalInfo,
                  ),
                ),
              ],
            ),
      subtitle: subtitle == null
          ? null
          : Div(
              style: .new(fontSize: 13, color: detail),
              child: subtitle,
            ),
      trailing: end ?? (onTap == null ? null : const IosListTileChevron()),
    );
  }
}

/// 列表末端的导航指示。默认按文字方向指向下一页，不单独响应点击。
class const IosListTileChevron({
  super.key,

  /// 正方形边长。
  final double size = 20,

  /// 省略时使用随对比度变化的次要图标色。
  final Color? color,
}) extends StatelessWidget {
  this : assert(size >= 0);

  @override
  Widget build(BuildContext context) => Icon.svg(
    '<svg viewBox="0 0 20 20"><path d="m7 4 6 6-6 6" stroke="currentColor" '
    'stroke-width="2.3" stroke-linejoin="round" stroke-linecap="round" fill="none"/></svg>',
    size: size,
    color: color ?? Div.of(context).textColor.withValues(alpha: MediaQuery.highContrastOf(context) ? .7 : .4),
    matchTextDirection: true,
  );
}
