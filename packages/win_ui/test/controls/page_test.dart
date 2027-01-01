import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder button(String name) => find.byWidgetPredicate((w) => w is Button && w.child == name);
  WinPageSettings preview(WidgetTester t) => t.widget<WinPagePreview>(find.byType(WinPagePreview)).settings;
  Future<List<WinPageSettings?>> open(WidgetTester t, {double scale = 1, bool dark = false}) async {
    final result = <WinPageSettings?>[];
    await t.pumpWidget(
      WinStage.build(
        Builder(
          builder: (context) => Button(
            child: '页面设置',
            onTap: (_) async {
              result.add(await WinPageSetupDialog.show(context));
            },
          ),
        ),
        animations: false,
        scale: scale,
        dark: dark,
      ),
    );
    await t.tap(button('页面设置'));
    await t.pumpAndSettle();
    return result;
  }

  Future<void> alt(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(key);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
  }

  testWidgets('PageSetupDlgW 对照：在 96 与 168 DPI 下对齐纸张、编辑框和确认按钮', (t) async {
    addTearDown(t.view.reset);
    for (final (ratio, w, h, x, y) in [(1.0, 420, 510, 207, 361), (1.75, 780, 840, 384, 595)]) {
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(760, 660) * ratio;
      final result = await open(t);
      final box = t.getRect(find.byType(WinDialog));
      final left = t.getRect(find.byKey(const ValueKey('左(L):')));
      expect((box.width - 2) * ratio, closeTo(w, .01));
      expect((box.height - 32) * ratio, closeTo(h, .01));
      expect((left.left - box.left - 1) * ratio, closeTo(x, .01));
      expect((left.top - box.top - 31) * ratio, closeTo(y, .01));
      expect(preview(t).millimeters, const Size(210, 297));
      expect(t.widget<WinComboBox<String>>(find.byType(WinComboBox<String>)).disabled, isTrue);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(result, [null]);
    }
  });

  testWidgets('边距错误同时指出相对两侧，预览保留最后有效值，方向与小数毫米一同提交', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final result = await open(t);
    await alt(t, .keyL);
    for (final raw in ['', '-1', 'NaN', '1e3', '19.125', '191']) {
      t.testTextInput.enterText(raw);
      await t.pumpAndSettle();
      expect(t.widget<Button>(button('确定')).disabled, isTrue, reason: raw);
      expect(preview(t), const WinPageSettings());
    }
    expect(
      t.widgetList<Input>(find.byType(Input)).where((w) => (w.themeData as WinInputThemeData?)?.error == true),
      hasLength(2),
    );
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(result, isEmpty);
    await alt(t, .keyA);
    expect(preview(t).landscape, isTrue);
    await alt(t, .keyL);
    t.testTextInput.enterText('12.75');
    await t.pumpAndSettle();
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(result.single!.millimeters, const Size(297, 210));
    expect(result.single!.margins, const EdgeInsets.fromLTRB(12.75, 21, 19, 21));
  });

  testWidgets('小屏双倍字级有可滚动的替代布局，取消不会接受已更新的预览', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(304, 390);
    addTearDown(t.view.reset);
    final result = await open(t, scale: 2, dark: true);
    await alt(t, .keyA);
    expect(preview(t).landscape, isTrue);
    final cancel = button('取消');
    await Scroll.reveal(t.element(cancel));
    await t.pumpAndSettle();
    await t.tap(cancel);
    await t.pumpAndSettle();
    expect(result, [null]);
    expect(t.takeException(), isNull);
  });
}
