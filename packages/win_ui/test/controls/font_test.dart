import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder command(String name) => find.byWidgetPredicate((w) => w is WinButton && w.child == name);
  Finder edit(int i) => find.descendant(of: find.byType(WinSimpleComboBox).at(i), matching: find.byType(WinInput));

  Future<List<WinTextFormat?>> open(WidgetTester t, {double scale = 1, bool dark = false}) async {
    final results = <WinTextFormat?>[];
    await t.pumpWidget(
      WinStage.build(
        Builder(
          builder: (context) => WinButton(
            child: '字体',
            onTap: (_) async {
              results.add(await WinFontDialog.show(context, initial: const .new(size: 16, color: .new(0xff000000))));
            },
          ),
        ),
        animations: false,
        scale: scale,
        dark: dark,
      ),
    );
    await t.tap(command('字体'));
    await t.pumpAndSettle();
    return results;
  }

  testWidgets('字体对话框沿用 Win32 对话框单位，96 和 168 DPI 的三列和右侧命令不随设备取整漂移', (t) async {
    addTearDown(t.view.reset);
    for (final (dpr, width, height, left, top) in [(1.0, 502, 417, 12, 34), (1.75, 933, 686, 23, 56)]) {
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(860, 580) * dpr;
      final results = await open(t);
      final dialog = t.getRect(find.byType(WinDialog));
      expect((dialog.width - 2) * dpr, closeTo(width, .01));
      expect((dialog.height - 32) * dpr, closeTo(height, .01));
      expect((t.getTopLeft(edit(0)).dx - dialog.left - 1) * dpr, closeTo(left, .01));
      expect((t.getTopLeft(edit(0)).dy - dialog.top - 31) * dpr, closeTo(top, .01));
      expect(t.getTopLeft(command('确定')).dx, greaterThan(t.getTopRight(edit(2)).dx));
      expect(t.state<InputState>(edit(2)).text, '小四');
      final first = find.byKey(const ValueKey('系统默认'));
      expect(first.hitTestable(), findsOne);
      expect((t.getTopLeft(first).dy - t.getBottomLeft(edit(0)).dy) * dpr, closeTo(1, 1.5));
      expect(t.widget<WinComboBox<int>>(find.byType(WinComboBox<int>)).selectedLeadingWidth, isPositive);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(results, [null]);
    }
  });

  testWidgets('对话框跨屏调整字形、字号和字体列表，保留编辑器与草稿，接受细体并可切到粗体', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(900, 680);
    addTearDown(t.view.reset);
    final results = await open(t);
    await t.tap(find.byKey(const ValueKey('细体 倾斜')));
    await t.pumpAndSettle();
    final field = t.state<InputState>(edit(1));
    for (final (ratio, width) in [(1.25, 646), (1.5, 789), (1.75, 933), (2.0, 1005), (1.0, 502)]) {
      t.view.physicalSize = const Size(900, 680) * ratio;
      t.view.devicePixelRatio = ratio;
      await t.pumpAndSettle();
      expect(t.state<InputState>(edit(1)), same(field));
      expect(field.text, '细体 倾斜');
      expect((t.getSize(find.byType(WinDialog)).width - 2) * ratio, closeTo(width, .01));
      expect(t.takeException(), isNull);
    }
    await t.tap(command('确定'));
    await t.pumpAndSettle();
    final result = results.single!;
    expect(result.family, isNull);
    expect(result.style.fontFamily, isNull);
    expect(result.weight, FontWeight.w300);
    expect(result.italic, isTrue);
    expect(result.withEffect(.bold, true).weight, FontWeight.w700);
    expect(result.withColor(null).withFont(null, 10).weight, FontWeight.w300);
  });

  testWidgets('字号可输入磅数和中文号名，错误时不可提交，Alt 助记键和勾选效果共同写入结果', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final results = await open(t);
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(.keyU);
    await t.sendKeyEvent(.keyS);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
    expect(t.state<InputState>(edit(2)).focused, isTrue);
    t.testTextInput.enterText('0');
    await t.pumpAndSettle();
    expect(t.widget<WinButton>(command('确定')).disabled, isTrue);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(results, isEmpty);
    t.testTextInput.enterText('13.5');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('粗体')));
    await t.pumpAndSettle();
    await t.tap(command('确定'));
    await t.pumpAndSettle();
    final result = results.single!;
    expect(result.size, 18);
    expect(result.underline, isTrue);
    expect(result.bold, isTrue);
    expect(result.italic, isFalse);
    expect(result.color, const Color(0xff000000));
  });

  testWidgets('小屏两倍字级允许滚动到取消，放弃草稿不影响外部值', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(302, 360);
    addTearDown(t.view.reset);
    final results = await open(t, scale: 2, dark: true);
    expect(find.byType(WinSimpleComboBox), findsNWidgets(3));
    final cancel = command('取消');
    await ScrollScope.reveal(t.element(cancel));
    await t.pumpAndSettle();
    expect(cancel.hitTestable(), findsOne);
    await t.tap(cancel);
    await t.pumpAndSettle();
    expect(results, [null]);
  });
}
