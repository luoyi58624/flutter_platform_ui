part of 'index.dart';

extension on _ClockState {
  Widget _m3Help(BuildContext context, StyleContext vars) {
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    final zh = Localizations.maybeLocaleOf(context)?.languageCode == 'zh';
    return Div(
      style: .new(
        width: '100%',
        height: 40,
        alignment: .centerStart,
        direction: Directionality.of(context),
        padding: .fromLTRB(24, 12, 24, 0),
        color: vars.iconColor,
        fontSize: 14,
        fontWeight: .w500,
        maxLines: 1,
        textOverflow: .ellipsis,
      ),
      child: labels?.timePickerDialHelpText ?? (zh ? '选择时间' : 'Select time'),
    );
  }

  /// 活动单位用主容器色，其他单位用高层表面。秒数打开时整组按可用宽度等比收紧。
  Style _m3Unit(StyleContext vars, bool active) => .new(
    userSelect: .none,
    cursor: SystemMouseCursors.click,
    alignment: .center,
    minWidth: 96,
    minHeight: 80,
    padding: .symmetric(horizontal: 12),
    fontSize: 52,
    lineHeight: 64 / 52,
    borderRadius: .circular(8),
    bgColor: active ? vars.primaryContainer : vars.surfaceContainerHighest,
    color: active ? vars.onPrimaryContainer : vars.textColor,
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineColor: vars.primary)),
  );
}
