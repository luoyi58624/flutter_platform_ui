part of 'select.dart';

const _defaultTriggerStyle = Style(
  width: '100%',
  minWidth: 120,
  minHeight: 40,
  padding: .symmetric(horizontal: 10),
  color: .new(0xff24324a),
  iconSize: 16,
  bgColor: .new(0xffffffff),
  border: .all(borderColor: .new(0xffc2cddd)),
  borderRadius: .all(.circular(6)),
  onFocusWithin: .new(border: .all(borderColor: .new(0xff2861dd))),
  onDisabled: .new(bgColor: .new(0xfff4f7fc), opacity: .6),
);

const _defaultPlaceholderStyle = Style(color: .new(0xff687991));
const _defaultArrowStyle = Style(iconSize: 10, iconColor: .new(0xff53637a));

const _defaultPanelStyle = Style(
  padding: .symmetric(horizontal: 8),
  bgColor: .new(0xffffffff),
  color: .new(0xff24324a),
  border: .all(borderColor: .new(0xffc2cddd)),
  borderRadius: .all(.circular(8)),
  clipBehavior: .antiAlias,
);

/// 高亮和业务选中是两个独立状态。
extension _SelectOptionStyle<T extends Object> on SelectOptionState<T> {
  Style get _defaultStyle => .new(
    alignment: AlignmentDirectional.centerStart,
    userSelect: .none,
    cursor: SystemMouseCursors.click,
    bgColor: active ? const .new(0xfff4f7fc) : null,
    onSelected: const .new(color: .new(0xff2861dd), iconColor: .new(0xff2861dd), fontWeight: .w600),
    onDisabled: const .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
  );
}
