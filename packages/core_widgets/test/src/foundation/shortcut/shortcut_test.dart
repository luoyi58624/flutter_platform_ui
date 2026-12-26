import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    '同一个 Shortcut 可直接匹配按键，也能作为 CallbackShortcuts 的绑定',
    (tester) async {
      final apple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
      final primary = apple ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
      final other = apple ? LogicalKeyboardKey.controlLeft : LogicalKeyboardKey.metaLeft;
      const saveAs = Shortcut(.keyS, primary: true, shift: true);
      expect(saveAs.label, apple ? '⇧⌘S' : 'Ctrl+Shift+S');
      expect(
        Shortcut.redo.label,
        apple
            ? '⇧⌘Z'
            : defaultTargetPlatform == TargetPlatform.windows
            ? 'Ctrl+Y'
            : 'Ctrl+Shift+Z',
      );
      final events = <String>[];
      await tester.pumpWidget(
        CallbackShortcuts(
          bindings: {saveAs: () => events.add('binding')},
          child: Focus(
            autofocus: true,
            onKeyEvent: (_, event) {
              if (saveAs.matches(event)) events.add('direct');
              return .ignored;
            },
            child: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyDownEvent(primary);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftRight);
      await tester.sendKeyDownEvent(other);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(other);
      expect(events, isEmpty);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftRight);
      await tester.sendKeyUpEvent(primary);
      expect(events, ['direct', 'binding']);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('合成事件不能执行命令，Esc 不接受未声明的修饰键', (tester) async {
    const key = KeyDownEvent(physicalKey: .escape, logicalKey: .escape, timeStamp: Duration.zero);
    const synthetic = KeyDownEvent(
      physicalKey: .escape,
      logicalKey: .escape,
      timeStamp: Duration.zero,
      synthesized: true,
    );
    expect(Shortcut.escape.matches(key), isTrue);
    expect(Shortcut.escape.matches(synthetic), isFalse);
    expect(Shortcut.escape.accepts(synthetic, HardwareKeyboard.instance), isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    expect(Shortcut.escape.matches(key), isFalse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  });
}
