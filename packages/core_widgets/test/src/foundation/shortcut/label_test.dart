import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('方向、空格和删除类键使用符号，修饰键沿用当前平台的写法', (tester) async {
    final apple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
    expect(Shortcut(.backspace, primary: true).label, apple ? '⌘⌫' : 'Ctrl+⌫');
    expect(Shortcut(.delete).label, '⌦');
    expect(Shortcut(.space).label, '␣');
    expect(Shortcut(.space, control: true).label, apple ? '⌃␣' : 'Ctrl+␣');
    expect(Shortcut.copy.label, apple ? '⌘C' : 'Ctrl+C');
    expect(Shortcut.paste.label, apple ? '⌘V' : 'Ctrl+V');
    expect(Shortcut(.arrowLeft, control: true, alt: true).label, apple ? '⌃⌥←' : 'Ctrl+Alt+←');
    expect(Shortcut(.arrowRight, control: true, alt: true).label, apple ? '⌃⌥→' : 'Ctrl+Alt+→');
    expect(Shortcut(.arrowUp).label, '↑');
    expect(Shortcut(.arrowDown).label, '↓');
  }, variant: TargetPlatformVariant.all());

  testWidgets('非 Apple 平台其余特殊键保留键帽名称或常用缩写', (tester) async {
    expect(Shortcut(.enter).label, 'Enter');
    expect(Shortcut(.numpadEnter).label, 'Num Enter');
    expect(Shortcut(.escape).label, 'Esc');
    expect(Shortcut(.tab).label, 'Tab');
    expect(Shortcut(.home).label, 'Home');
    expect(Shortcut(.end).label, 'End');
    expect(Shortcut(.pageUp).label, 'PgUp');
    expect(Shortcut(.pageDown).label, 'PgDn');
    expect(Shortcut(.insert).label, 'Ins');
    expect(Shortcut(.clear).label, 'Clear');
    expect(Shortcut(.capsLock).label, 'Caps Lock');
    expect(Shortcut(.numLock).label, 'Num Lock');
    expect(Shortcut(.scrollLock).label, 'ScrLk');
    expect(Shortcut(.printScreen).label, 'PrtSc');
    expect(Shortcut(.pause).label, 'Pause');
    expect(Shortcut(.contextMenu).label, 'Menu');
    expect(Shortcut(.f12).label, 'F12');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.linux}));

  testWidgets('Apple 菜单使用键盘符号，按 Control、Option、Shift、Command 排列修饰键', (tester) async {
    expect(Shortcut(.keyA, control: true, alt: true, shift: true, meta: true).label, '⌃⌥⇧⌘A');
    expect(Shortcut(.enter, primary: true).label, '⌘↩');
    expect(Shortcut(.numpadEnter).label, '⌤');
    expect(Shortcut(.escape).label, '⎋');
    expect(Shortcut(.tab).label, '⇥');
    expect(Shortcut(.home).label, '↖');
    expect(Shortcut(.end).label, '↘');
    expect(Shortcut(.pageUp).label, '⇞');
    expect(Shortcut(.pageDown).label, '⇟');
    expect(Shortcut(.clear).label, '⌧');
    expect(Shortcut(.capsLock).label, '⇪');
    expect(Shortcut(.printScreen).label, 'PrtSc');
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.iOS}));
}
