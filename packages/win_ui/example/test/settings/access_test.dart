import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  testWidgets('文本先预览再应用，关闭动画、隐藏与恢复桌面背景不丢失壁纸', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .text);
    final p = d.session.prefs;
    final image = p.wallpaper;
    await d.click(d.key('text-scale'));
    expect(p.textScale, 1);
    await d.click(d.key('apply-text'));
    expect(p.textScale, closeTo(1.5, .05));
    await d.hit(d.key('animations'));
    await d.hit(d.key('show-wallpaper'));
    expect(p.animations, isFalse);
    expect(p.showWallpaper, isFalse);
    expect(p.wallpaper, image);
    await d.save('settings-large-text');
    p.restoreDisplay();
    await d.settle();
    expect(p.textScale, 1);
    expect(p.showWallpaper, isTrue);
    expect(d.window, same(d.settings));
  });

  testWidgets('黑白高对比度覆盖普通主题，关闭后完整保留原来的颜色、透明度与亮度', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .contrast);
    final p = d.session.prefs;
    p.update((p) {
      p.accent = const Color(0xffb03080);
      p.brightness = 84;
    });
    await d.settle();
    await d.click(d.key('contrast'));
    expect(p.dark, isTrue);
    expect(p.surface, const Color(0xff000000));
    expect(p.transparency, isFalse);
    await d.save('settings-contrast');
    await d.choose('contrast-theme', false);
    expect(p.surface, const Color(0xffffffff));
    expect(p.foreground, const Color(0xff000000));
    await d.go(.colors);
    expect(d.key('windows-colors'), findsNothing);
    await d.go(.contrast);
    await d.hit(d.key('contrast'));
    expect(p.dark, isFalse);
    expect(p.accent, const Color(0xffb03080));
    expect(p.brightness, 84);
    expect(p.transparency, isTrue);
  });

  testWidgets('新光标粗细实际传入文本框，放大镜覆盖整个应用并可透过镜片关闭', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .cursor);
    final p = d.session.prefs;
    await d.click(d.key('caret-width'));
    expect(p.caretWidth, greaterThan(4));
    final input = d.key('caret-preview');
    await d.click(input);
    await d.type('正在测试');
    expect(t.state<InputState>(input).caretGeometry.value!.width, p.caretWidth);
    await d.save('settings-cursor');
    await d.hit(d.key('pointer-ring'));
    expect(p.largerCursor, isTrue);
    await d.go(.magnifier);
    await d.click(d.key('zoom-plus'));
    expect(p.magnification, 175);
    await d.click(d.key('magnifier'));
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    // 前面的鼠标点击已经将该设备注册到 MouseTracker，直接继续移动。
    await mouse.moveTo(Offset.zero);
    final point = t.getCenter(d.key('magnifier'));
    await mouse.moveTo(point);
    await d.settle();
    expect(t.widget<RawMagnifier>(find.byType(RawMagnifier)).magnificationScale, 1.75);
    await d.save('settings-magnifier');
    await mouse.down(point);
    await mouse.up();
    await d.settle();
    expect(p.magnifier, isFalse);
    expect(find.byType(RawMagnifier), findsNothing);
  });

  testWidgets('焦点提示只使用公开标签，移动输入焦点与锁屏不会泄露正在编辑的字符', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .narrator);
    final p = d.session.prefs;
    await d.click(d.key('reader'));
    expect(p.narrator, isTrue);
    final hint = d.key('focus-description');
    await d.hit(d.key('test-reader-input'));
    await d.type('只存在于输入框中');
    expect(t.widget<Text>(hint).data, '示例输入 输入框');
    await d.save('settings-reader');
    await d.press(.tab);
    expect(t.widget<Text>(hint).data, '示例按钮 按钮');
    d.session.screen.value = SessionScreen.locked;
    await d.settle();
    expect(hint, findsNothing);
    await d.press(.enter);
    await d.hit(d.key('focus-label'));
    expect(hint, findsNothing);
    expect(t.widget<WinCheckbox>(d.key('focus-live')).disabled, isTrue);
  });

  testWidgets('所有轻松使用页面在两倍字号、最小宽度和高对比度下可操作', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .text, scale: 2, size: const Size(320, 350));
    d.session.prefs.update((p) => p.highContrast = true);
    await d.settle();
    for (final page in SettingPage.values.where((p) => p.group == .access)) {
      await d.go(page);
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
  });
}
