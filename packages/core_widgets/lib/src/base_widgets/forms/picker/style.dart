part of 'picker.dart';

const _defaultLabelStyle = Style(minHeight: 32, alignment: .center, fontSize: 13, fontWeight: .w500);

/// 当前列的键盘焦点只标记在已选行上。
extension _PickerOptionStyle<T extends Object> on PickerOptionState<T> {
  Style get _defaultStyle => .new(
    alignment: .center,
    userSelect: .none,
    textOverflow: .ellipsis,
    maxLines: 1,
    borderRadius: .circular(6),
    onSelected: const .new(bgColor: .new(0xfff4f7fc), color: .new(0xff2861dd), fontWeight: .w600),
    onDisabled: const .new(opacity: .45),
    outline: focused ? const .new(outlineColor: .new(0xff2861dd), outlineWidth: 2, outlineOffset: -2) : null,
  );
}
