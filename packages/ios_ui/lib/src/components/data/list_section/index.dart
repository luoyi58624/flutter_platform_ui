import 'package:core_widgets/base_widgets.dart' show ListGroup, ListTile, TokenExt, Tokens, Divider;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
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
    this.dividerInset = 16,
    this.style,
  }) : _inset = false,
       assert(dividerInset >= 0);

  /// 带圆角和水平留白的设置分组。
  const IosListSection.insetGrouped({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.dividerInset = 16,
    this.style,
  }) : _inset = true,
       assert(dividerInset >= 0);

  final bool _inset;

  /// 按顺序排列的设置行。可传入 [IosListTile] 或自定义组件。
  final List<Widget> children;

  /// 组标题和下方说明，可使用文字或组件。
  final Object? header, footer;

  /// 分隔线在阅读起始侧的留白。带前缀时可增大以对齐标题。
  final double dividerInset;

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
                padding: EdgeInsetsDirectional.only(start: dividerInset),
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

/// 设置行。整行操作与行内开关、按钮互相独立，不重复触发。
class IosListTile extends StatelessWidget {
  /// 有 onTap 且没有 trailing 时自动显示箭头，可通过 showChevron 关闭。
  const IosListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.additionalInfo,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.disabled = false,
    this.selected = false,
    this.style,
  });

  /// 主标题和可选副标题。
  final Object title;
  final Object? subtitle;

  /// 起始侧的图标或组件。
  final Object? leading;

  /// 结束侧的辅助信息，例如当前选择的名称。
  final Object? additionalInfo;

  /// 末尾操作，可直接放入 Switch。
  final Object? trailing;

  /// 点击、键盘或读屏激活整行时回调。
  final EventHandler<TapEventDetails>? onTap;

  /// 是否在可点击行上自动补充导航箭头。
  final bool showChevron;

  /// 禁止整行及嵌套控件交互。
  final bool disabled;

  /// 是否标记为已选中。
  final bool selected;

  /// 局部样式，覆盖默认高度、留白和颜色。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final appearance = ControlSkin.of(context)._list;
    final vars = Div.of(context);
    final ink = vars.textColor;
    final detail = ink.withValues(alpha: MediaQuery.highContrastOf(context) ? .85 : .58);
    final end = trailing ?? (showChevron && onTap != null ? const IosListTileChevron() : null);
    return ListTile(
      disabled: disabled,
      selected: selected,
      onTap: onTap,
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
      leading: leading,
      trailing: end,
    );
  }
}

/// 列表末端的导航指示。默认按文字方向指向下一页，不单独响应点击。
class IosListTileChevron extends StatelessWidget {
  /// 默认使用 20 点的方形图标槽。
  const IosListTileChevron({super.key, this.size = 20, this.color}) : assert(size >= 0);

  /// 正方形边长。
  final double size;

  /// 省略时使用随对比度变化的次要图标色。
  final Color? color;

  @override
  Widget build(BuildContext context) => Icon.svg(
    '<svg viewBox="0 0 20 20"><path d="m7 4 6 6-6 6" stroke="currentColor" '
    'stroke-width="2.3" stroke-linejoin="round" stroke-linecap="round" fill="none"/></svg>',
    size: size,
    color: color ?? Div.of(context).textColor.withValues(alpha: MediaQuery.highContrastOf(context) ? .7 : .4),
    matchTextDirection: true,
  );
}
