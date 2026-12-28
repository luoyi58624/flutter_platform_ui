import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late DesktopSession s;
  Future<void> setup(WidgetTester t, {Size size = const Size(1280, 768), double scale = 1}) async {
    d = DeskHarness(t, Applications.build);
    s = d.session;
    await d.mount(size: size, scale: scale);
  }

  Finder preview(WinWindow w) => find.byWidgetPredicate((e) => e is WinWindowPreview && e.window == w);
  WinWindow selected() =>
      d.t.widget<WinWindowPreview>(find.byWidgetPredicate((e) => e is WinWindowPreview && e.selected)).window;
  Future<void> snap(LogicalKeyboardKey key) async {
    await d.t.sendKeyDownEvent(.metaLeft);
    await d.press(key);
    await d.t.sendKeyUpEvent(.metaLeft);
    await d.settle();
  }

  testWidgets('按住 Ctrl 循环最近使用的窗口，Shift 反向，Esc 取消，松开后才还原；置顶不影响次序', (t) async {
    await setup(t);
    final calc = s.launch(.calculator)..alwaysOnTop = true;
    await d.settle();
    final files = s.launch(.explorer);
    await d.settle();
    final settings = s.launch(.settings);
    await d.settle();
    files.minimize();
    await d.settle();
    expect(s.switchOrder, [settings, files, calc]);
    await t.sendKeyDownEvent(.controlLeft);
    await d.press(.f6);
    expect(d.key('window-switcher'), findsOne);
    expect(selected(), files);
    expect(files.minimized, isTrue);
    expect(settings.active, isTrue);
    await d.save('window-switcher');
    await d.press(.f6);
    expect(selected(), calc);
    await d.press(.f6, shift: true);
    expect(selected(), files);
    await d.press(.escape);
    await t.sendKeyUpEvent(.controlLeft);
    await d.settle();
    expect(d.key('window-switcher'), findsNothing);
    expect(files.minimized, isTrue);
    expect(settings.active, isTrue);
    await d.press(.f6, ctrl: true);
    expect(files.active, isTrue);
    expect(files.minimized, isFalse);
    expect(s.windows.stack.last, calc);
    await d.press(.tab, alt: true);
    expect(settings.active, isTrue);
    await d.press(.tab, alt: true, shift: true);
    expect(calc.active, isTrue);
  });

  testWidgets('跨桌面切换遵守设置；固定切换器中关闭草稿先收起切换器，取消不丢正文', (t) async {
    await setup(t);
    final note = s.launch(.notepad);
    await d.settle();
    await d.type('正在编辑');
    final editor = t.state<InputState>(find.byType(WinTextEditor));
    s.windows.createWorkspace();
    final calc = s.launch(.calculator);
    await d.settle();
    await d.press(.f6, ctrl: true);
    expect(calc.active, isTrue);
    s.prefs.update((p) => p.switchAllDesktopWindows = true);
    await d.settle();
    await d.press(.tab, ctrl: true, alt: true);
    expect(selected(), note);
    expect(calc.active, isTrue);
    await d.press(.delete);
    expect(d.key('window-switcher'), findsNothing);
    expect(note.active, isTrue);
    expect(d.key('note-cancel'), findsOne);
    await d.click(d.key('note-cancel'));
    expect(note.closed, isFalse);
    expect(editor.text, '正在编辑');
    expect(editor.focused, isTrue);
    await d.press(.tab, ctrl: true, alt: true);
    await d.click(preview(calc));
    expect(calc.active, isTrue);
  });

  testWidgets('标题栏拖到左侧后选择右半屏，奇数宽度无缝；不提供运行框和其他桌面的窗口', (t) async {
    await setup(t, size: const Size(1281, 768));
    final other = s.launch(.notepad);
    await d.settle();
    s.windows.createWorkspace();
    final run = s.launch(.run);
    await d.settle();
    final settings = s.launch(.settings);
    await d.settle();
    final calc = s.launch(.calculator);
    await d.settle();
    final files = s.launch(.explorer);
    await d.settle();
    final origin = files.boundsFor(s.workArea);
    final mouse = await t.startGesture(origin.topCenter + const Offset(0, 14), kind: PointerDeviceKind.mouse);
    await mouse.moveTo(const Offset(1, 320));
    await t.pump();
    expect(d.key('snap-assist'), findsNothing);
    await mouse.up();
    await d.settle();
    expect(files.mode, WinWindowMode.left);
    expect(t.getRect(d.key('snap-assist')), const Rect.fromLTWH(640, 0, 641, 728));
    expect(preview(other), findsNothing);
    expect(preview(run), findsNothing);
    expect(preview(calc), findsOne);
    expect(preview(settings), findsOne);
    await d.save('snap-assist');
    await d.click(preview(settings));
    expect(settings.active, isTrue);
    expect(settings.mode, WinWindowMode.right);
    expect(files.boundsFor(s.workArea).right, settings.boundsFor(s.workArea).left);
    expect(d.key('snap-assist'), findsNothing);
    await d.save('snap-pair');
    files.activate();
    await d.settle();
    await snap(.arrowLeft);
    expect(d.key('snap-assist'), findsNothing, reason: '另一侧已经贴靠，无需再给建议');
  });

  testWidgets('控件演示窗连续越过左右和任务栏，拖回时不触发贴靠助手', (t) async {
    await setup(t);
    s.launch(.controls);
    final w = s.launch(.controls, page: 'actions');
    await d.settle();
    final before = w.boundsFor(s.workArea);
    final start = before.topCenter + const .new(0, 14);
    final pin = d.key('pin');
    final origin = t.getTopLeft(pin);
    final mouse = await t.startGesture(start, kind: .mouse);
    for (final (name, point) in [
      ('left', const Offset(0, 256)),
      ('right', const Offset(1279, 322)),
      ('bottom', const Offset(590, 756)),
      ('top', const Offset(610, 0)),
    ]) {
      await mouse.moveTo(point);
      if (name == 'left') {
        await t.pump();
        await t.pump(const .new(milliseconds: 100));
        await d.save('drag-contact');
      }
      await d.settle();
      await d.save('drag-$name');
      final grab = Offset(point.dx, point.dy.clamp(0, s.workBounds.bottom));
      expect(t.getTopLeft(pin), origin + (grab - start));
      expect(w.boundsFor(s.workArea), before);
      expect(d.key('snap-assist'), findsNothing);
    }
    await mouse.moveTo(start);
    await mouse.up();
    await d.settle();
    expect(w.mode, WinWindowMode.normal);
    expect(w.boundsFor(s.workArea), before);
    expect(d.key('snap-assist'), findsNothing);
  });

  testWidgets('175% 资源管理器连续掠过四边，客户区相对抓点的漂移不超过半个物理像素', (t) async {
    const display = Size(2560, 1600);
    const ratio = 1.75;
    // 录屏宽度 1920，取标题栏上距窗框左上角 (752, 20) 的同一抓点。
    const scale = ratio * .75;
    await setup(t, size: display / ratio);
    t.view.devicePixelRatio = ratio;
    t.view.physicalSize = display;
    await d.settle();
    final files = s.launch(.explorer)..setBounds(.fromLTWH(274, 77, 1350 / scale, 865 / scale));
    await d.settle();
    final client = find.byWidget(files.child);
    final initial = t.getTopLeft(client);
    final start = const Offset(1112, 121) / scale;
    final mouse = await t.startGesture(start, kind: .mouse);
    for (final point in const <Offset>[
      .new(1161, 0),
      .new(1381, 264),
      .new(0, 448),
      .new(0, 224),
      .new(1920, 250),
      .new(1920, 322),
      .new(727, 1147),
      .new(448, 1147),
      .new(0, 895),
      .new(197, 0),
      .new(1071, 174),
    ]) {
      final to = point / scale;
      await mouse.moveTo(to);
      await t.pump(const .new(microseconds: 33333));
      final drift = (t.getTopLeft(client) - initial - (to - start)) * ratio;
      expect(drift.dx.abs(), lessThanOrEqualTo(.500001), reason: '横向 $point');
      expect(drift.dy.abs(), lessThanOrEqualTo(.500001), reason: '纵向 $point');
    }
    final placed = t.getRect(client);
    await mouse.up();
    await d.settle();
    expect(t.getRect(client), placed);
    expect(files.mode, WinWindowMode.normal);
  });

  testWidgets('按键贴靠与助手可分别关闭，Esc 取消不撤销原窗口，移动候选后用回车确认', (t) async {
    await setup(t);
    final files = s.launch(.explorer);
    await d.settle();
    final calc = s.launch(.calculator);
    await d.settle();
    final note = s.launch(.notepad);
    await d.settle();
    s.prefs.update((p) => p.snapping = false);
    await d.settle();
    await snap(.arrowRight);
    expect(note.mode, WinWindowMode.normal);
    s.prefs.update(
      (p) => p
        ..snapping = true
        ..snapAssist = false,
    );
    await d.settle();
    await snap(.arrowRight);
    expect(note.mode, WinWindowMode.right);
    expect(d.key('snap-assist'), findsNothing);
    s.prefs.update((p) => p.snapAssist = true);
    await d.settle();
    await snap(.arrowLeft);
    expect(selected(), calc);
    await d.press(.escape);
    expect(d.key('snap-assist'), findsNothing);
    expect(note.mode, WinWindowMode.left);
    expect(note.active, isTrue);
    await snap(.arrowRight);
    await d.press(.arrowRight);
    expect(selected(), files);
    await d.press(.enter);
    expect(files.active, isTrue);
    expect(files.mode, WinWindowMode.left);
    expect(note.mode, WinWindowMode.right);
  });

  testWidgets('最小化所有窗口后快速切换还原最近的窗口，受限宽度不强行分屏', (t) async {
    await setup(t, size: const Size(580, 560));
    s.launch(.calculator);
    final latest = s.launch(.notepad);
    await d.settle();
    s.windows.toggleDesktop();
    await d.settle();
    expect(s.windows.active, isNull);
    await d.press(.f6, ctrl: true);
    expect(latest.active, isTrue);
    await snap(.arrowLeft);
    expect(latest.mode, WinWindowMode.maximized);
    expect(d.key('snap-assist'), findsNothing);
  });

  testWidgets('320 窄窗与双倍文字：窗口多于一屏时自动揭示选中项，外部关闭时调整索引', (t) async {
    await setup(t, size: const Size(320, 348), scale: 2);
    final notes = [for (var i = 0; i < 6; i++) s.launch(.notepad, newWindow: true)];
    await d.settle();
    await d.press(.tab, alt: true, ctrl: true);
    await d.press(.end);
    expect(preview(notes.first).hitTestable(), findsOne);
    expect(selected(), notes.first);
    notes.first.close();
    await d.settle();
    expect(selected(), notes[1]);
    expect(preview(notes[1]).hitTestable(), findsOne);
    await d.save('switch-compact');
    await d.press(.enter);
    expect(notes[1].active, isTrue);
    expect(d.key('window-switcher'), findsNothing);
  });
}
