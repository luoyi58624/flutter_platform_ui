part of 'table.dart';

const _defaultStyle = TableStyle();

/// 表格尚未挂载时测量序号列用的字号，挂载后改用实际文字环境。
const _indexTextStyle = Style(fontSize: 15);

extension on TableStyle {
  /// 操作层单独响应焦点和悬停，不改变勾选框边长或命中范围。
  Style get _checkboxHitStyle {
    final accent = selectionActive.bgColor;
    return .new(
      width: controlHitSize,
      height: controlHitSize,
      alignment: .center,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      borderRadius: .circular(controlHitSize / 2),
      onHover: .new(bgColor: accent?.withValues(alpha: .08)),
      onTap: .new(bgColor: accent?.withValues(alpha: .16)),
      onFocusVisible: .new(bgColor: accent?.withValues(alpha: .16)),
      onDisabled: const .new(opacity: .36, cursor: SystemMouseCursors.forbidden),
    );
  }

  /// 半选和全选共用激活外观，仅标记不同。
  Style _selectionStyle(bool? state) => state == false ? selection : selection.merge(selectionActive);

  /// 可拖动的表头保留拖动光标，悬停和键盘反馈优先使用列自身的配置。
  Style _sortableHeaderStyle(Style cell, {required bool draggable}) {
    final tint = sortActive.iconColor ?? sortActive.color;
    return cell.copyWith(
      cursor: draggable ? cell.cursor : SystemMouseCursors.click,
      onHover: cell.onHover ?? Style(bgColor: tint?.withValues(alpha: .06)),
      onFocusVisible: cell.onFocusVisible ?? Style(bgColor: tint?.withValues(alpha: .12)),
    );
  }

  Style _sortIconStyle({required bool sorted}) {
    final icon = sorted ? sort.merge(sortActive) : sort;
    return icon.copyWith(iconSize: icon.iconSize ?? 8, iconColor: icon.iconColor ?? icon.color);
  }
}

extension on Style {
  /// 展开箭头跟随按钮颜色，按阅读方向旋转到朝下。
  Style _expandIconStyle(BuildContext context, bool expanded) => .new(
    iconSize: iconSize ?? 10,
    iconColor: iconColor ?? color ?? const .new(0xff727984),
    transform: expanded ? .rotate(Directionality.maybeOf(context) == .rtl ? -math.pi / 2 : math.pi / 2) : null,
    transition: const [.field(.transform, .new(milliseconds: 160))],
  );
}
