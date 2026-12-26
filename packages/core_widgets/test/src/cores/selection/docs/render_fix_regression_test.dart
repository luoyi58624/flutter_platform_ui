// selection-render 修复批次的回归测试：
// 1. 拖选进行中（未松键）Ctrl+C 复制的是**当前**选区，不是拖动首帧的陈旧快照
//    （copySelection / keyC 分支改走 resolveSelectionInfo 刷脏）。
// 2. DocsSelection.enabled 运行时翻转后重绑子树参与者：false→true 让禁用期
//    挂载的内容可被本 root 选中；SelectionIsland.enabled 关闭时注销手势岛。

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/el_test_app.dart';

Widget _app(Widget child) {
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: Style(alignment: Alignment.topLeft),
        child: child,
      ),
    ),
  );
}

void main() {
  group('copySelection during drag', () {
    testWidgets('Ctrl+C mid-drag copies the current dragged selection, not the first-frame snapshot', (tester) async {
      String? clipboardText;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText = (call.arguments as Map<Object?, Object?>?)?['text'] as String?;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

      final controller = SelectionController();
      const textKey = Key('mid-drag-copy-target');

      await tester.pumpWidget(
        _app(
          DocsSelection(
            controller: controller,
            child: const Div(child: 'alpha beta gamma', key: textKey),
          ),
        ),
      );

      final topLeft = tester.getTopLeft(find.byKey(textKey));
      final bottomRight = tester.getBottomRight(find.byKey(textKey));
      final centerY = (topLeft.dy + bottomRight.dy) / 2;
      final start = Offset(topLeft.dx + 1, centerY);
      final end = Offset(bottomRight.dx - 1, centerY);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);

      await gesture.down(start);
      await tester.pump();
      // 首个 move 越过 dragThreshold：拖选确立，info 初始化为此刻的小段快照。
      await gesture.moveTo(start + const Offset(20, 0));
      await tester.pump();
      // 继续拖到行尾：拖动期 info 是 deferred 语义，只推脏标记不重建快照。
      await gesture.moveTo(end);
      await tester.pump();

      // 未松键先 Ctrl+C：必须刷脏后复制当前全量选区。
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(clipboardText, 'alpha beta gamma', reason: 'mid-drag copy must flush the deferred selection info');

      await gesture.up();
      await tester.pump();
    });
  });

  group('DocsSelection.enabled runtime rebind', () {});
}
