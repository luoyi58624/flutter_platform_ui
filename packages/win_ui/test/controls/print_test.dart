import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder button(String label) => find.byWidgetPredicate((w) => w is WinButton && w.child == label);
  final more = find.byWidgetPredicate((w) => w is WinRepeatButton && w.semanticLabel == '增加份数');
  Future<List<WinPrintRequest?>> open(
    WidgetTester t, {
    bool selection = false,
    bool offline = false,
    double scale = 1,
  }) async {
    final result = <WinPrintRequest?>[];
    await t.pumpWidget(
      WinStage.build(
        Builder(
          builder: (context) => WinButton(
            child: '打印',
            onTap: (_) async {
              result.add(
                await WinPrintDialog.show(
                  context,
                  pageCount: 8,
                  selection: selection ? (first: 2, last: 5) : null,
                  printers: const [
                    .new('虚拟打印机', location: '本地'),
                    .new('备用', available: false),
                  ],
                  selected: offline ? '备用' : null,
                ),
              );
            },
          ),
        ),
        scale: scale,
        animations: false,
      ),
    );
    await t.tap(button('打印'));
    await t.pumpAndSettle();
    return result;
  }

  Future<void> alt(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(key);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
  }

  testWidgets('PrintDlgW 对照：客户区及起始页在 96 和 168 DPI 下对齐，紧凑份数框保留上下箭头', (t) async {
    addTearDown(t.view.reset);
    for (final (dpr, w, h, x, y) in [(1.0, 604, 400, 175, 259), (1.75, 1121, 658, 325, 427)]) {
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(780, 560) * dpr;
      final result = await open(t);
      final box = t.getRect(find.byType(WinDialog));
      final field = t.getRect(find.byKey(const ValueKey('从(F):')));
      expect((box.width - 2) * dpr, closeTo(w, .01));
      expect((box.height - 32) * dpr, closeTo(h, .01));
      expect((field.left - box.left - 1) * dpr, closeTo(x, .01));
      expect((field.top - box.top - 31) * dpr, closeTo(y, .01));
      expect(more.hitTestable(), findsOne);
      expect(t.widget<WinCheckbox>(find.byType(WinCheckbox)).disabled, isTrue);
      await t.tap(more);
      await t.pumpAndSettle();
      expect(t.widget<WinCheckbox>(find.byType(WinCheckbox)).disabled, isFalse);
      await t.tap(button('确定'));
      await t.pumpAndSettle();
      final job = result.single!;
      expect(job.pages.take(5), [1, 1, 2, 2, 3]);
      expect(job.count, 16);
    }
  });

  testWidgets('从、到与自动分页按实际份数生效，非法页码不能提交，属性对话框确认后回到当前草稿', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final result = await open(t);
    await alt(t, .keyF);
    t.testTextInput.enterText('9');
    await t.pumpAndSettle();
    expect(t.widget<WinButton>(button('确定')).disabled, isTrue);
    t.testTextInput.enterText('3');
    await t.pumpAndSettle();
    await alt(t, .keyT);
    t.testTextInput.enterText('5');
    await t.pumpAndSettle();
    await t.tap(more);
    await t.pumpAndSettle();
    await alt(t, .keyO);
    await t.tap(button('属性(P)...'));
    await t.pumpAndSettle();
    await alt(t, .keyA);
    await t.tap(button('确定').last);
    await t.pumpAndSettle();
    expect(result, isEmpty);
    await t.tap(button('确定'));
    await t.pumpAndSettle();
    final job = result.single!;
    expect(job.pages, [3, 4, 5, 3, 4, 5]);
    expect(job.count, 6);
    expect(job.settings.landscape, isTrue);
  });

  testWidgets('选定范围只用文档传入的页码，纸张设置取消不修改，关闭不用产生打印任务', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final result = await open(t, selection: true);
    await alt(t, .keyS);
    await alt(t, .keyP);
    await alt(t, .keyA);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    await t.tap(button('确定'));
    await t.pumpAndSettle();
    expect(result.single!.pages, [2, 3, 4, 5]);
    expect(result.single!.settings.landscape, isFalse);
    final second = await open(t);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(second, [null]);
  });

  testWidgets('直接编辑份数不能把小数静默截断，十亿页文档的输出顺序无需预分配', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final result = await open(t);
    await alt(t, .keyC);
    for (final text in ['', '0', '2.75', '1000']) {
      t.testTextInput.enterText(text);
      await t.pumpAndSettle();
      expect(t.widget<WinButton>(button('确定')).disabled, isTrue, reason: text);
    }
    t.testTextInput.enterText('13');
    await t.pumpAndSettle();
    await t.tap(button('确定'));
    await t.pumpAndSettle();
    expect(result.single!.copies, 13);
    const big = WinPrintRequest(
      printer: .new('示例'),
      first: 1,
      last: 1000000000,
      copies: 12,
      collate: true,
      settings: .new(),
    );
    expect(big.pages.take(3), [1, 2, 3]);
  });

  testWidgets('离线打印机不可提交，窄屏大字允许滚动到取消', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(308, 404);
    addTearDown(t.view.reset);
    final result = await open(t, offline: true, scale: 2);
    expect(t.widget<WinButton>(button('确定')).disabled, isTrue);
    final cancel = button('取消');
    await ScrollScope.reveal(t.element(cancel));
    await t.pumpAndSettle();
    await t.tap(cancel);
    await t.pumpAndSettle();
    expect(result, [null]);
    expect(t.takeException(), isNull);
  });
}
