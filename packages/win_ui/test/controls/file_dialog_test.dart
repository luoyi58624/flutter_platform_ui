import 'dart:async';

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder button(String id) => find.byKey(ValueKey('picker-$id'));

  testWidgets('文件名与目录选择同步，连续确认只进入一次异步校验，Alt+N 返回后可继续编辑', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final draft = ValueNotifier('初始.txt');
    addTearDown(draft.dispose);
    final pending = Completer<void>();
    final names = <String>[];
    var toggles = 0;
    final results = <String?>[];
    await t.pumpWidget(
      WinStage.build(
        Builder(
          builder: (context) => WinButton(
            child: '打开',
            onTap: (_) async {
              results.add(
                await WinFileDialog.show<String>(
                  context,
                  builder: (ctx) => WinFileDialog(
                    mode: .save,
                    name: draft,
                    browser: WinButton(
                      key: const ValueKey('choose'),
                      child: '文档',
                      onTap: (_) => draft.value = '清单.txt',
                    ),
                    onToggleNavigation: () => toggles++,
                    onSubmit: (name) async {
                      names.add(name);
                      if (names.length == 1) {
                        await pending.future;
                        return;
                      }
                      if (ctx.mounted) Navigator.pop(ctx, name);
                    },
                  ),
                ),
              );
            },
          ),
        ),
        animations: false,
      ),
    );
    await t.tap(find.byType(WinButton));
    await t.pumpAndSettle();
    final input = t.state<InputState>(find.byType(WinInput));
    expect(input.focused, isTrue);
    expect(input.selection.end, draft.value.length);
    await t.tap(find.byKey(const ValueKey('choose')));
    await t.pumpAndSettle();
    expect(input.text, '清单.txt');
    await t.tap(find.byType(WinCommandButton).last);
    await t.pumpAndSettle();
    expect(toggles, 1);
    await t.tap(button('submit'));
    await t.pumpAndSettle();
    await t.tap(button('submit'));
    await t.pumpAndSettle();
    expect(names, ['清单.txt']);
    pending.complete();
    await t.pumpAndSettle();
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(.keyN);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
    expect(input.focused, isTrue);
    expect(input.selection.start, 0);
    expect(input.selection.end, 6);
    t.testTextInput.enterText('完成.txt');
    await t.pumpAndSettle();
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(results, ['完成.txt']);
    expect(names, ['清单.txt', '完成.txt']);
  });

  testWidgets('窄屏双倍字级保留文件名和命令，文件夹不显示类型，Esc 与取消共用关闭请求', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(320, 370);
    addTearDown(t.view.reset);
    final draft = ValueNotifier('图片');
    addTearDown(draft.dispose);
    var cancelled = 0;
    for (final mode in WinFileDialogMode.values) {
      await t.pumpWidget(
        WinStage.build(
          WinFileDialog(
            mode: mode,
            browser: const SizedBox.expand(),
            fileType: const SizedBox(key: ValueKey('type'), height: 24),
            name: draft,
            onSubmit: (_) {},
            onCancel: () => cancelled++,
          ),
          width: 312,
          scale: 2,
          dark: true,
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('type')), mode == .folder ? findsNothing : findsOne);
      expect(button('cancel').hitTestable(), findsOne);
      expect(button('submit').hitTestable(), findsOne);
      await t.tap(button('cancel'));
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    expect(cancelled, 6);
  });
}
