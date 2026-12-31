import 'package:core_widgets/cores.dart' as core show Text;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';

void main() {
  late WinWindowManager manager;

  setUp(() => manager = WinWindowManager());
  tearDown(() => manager.dispose());

  WinWindow open(String id, {Widget? child, bool pinned = false, Offset? position}) => manager.open(
    id: id,
    title: id,
    child: child ?? core.Text('body $id'),
    position: position ?? const Offset(80, 60),
    size: const Size(450, 320),
    alwaysOnTop: pinned,
  );

  Finder button(String name) => find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == name);

  Widget host({bool aero = false, bool snap = true, ValueChanged<WinWindow>? onSnap, Widget? thumbnail}) {
    Components.instance = WinComponents(win7: aero);
    return App(
      child: WidgetsApp(
        color: const Color(0xff0078d4),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (_, navigator) => ThemeModeProvider(
          data: const .new(brightness: .light),
          child: thumbnail == null ? navigator! : Stack(children: [navigator!, thumbnail]),
        ),
        home: WinWindowHost(manager: manager, snap: snap, onSnap: onSnap),
      ),
    );
  }

  testWidgets('窗口预览整块切换、标题实时更新，切换选中项不重建缩略图，关闭按钮遵守拦截', (t) async {
    final allow = ValueNotifier(false);
    addTearDown(allow.dispose);
    final w = manager.open(
      id: 'draft',
      title: '未命名',
      icon: const WinIcon(.document),
      child: const core.Text('草稿'),
      canClose: () => allow.value,
    );
    w.minimize();
    Widget card({bool selected = false, double width = 236}) {
      Components.instance = const WinComponents();
      return App(
        child: WidgetsApp(
          color: const Color(0xff0078d4),
          builder: (context, _) => Center(
            child: SizedBox(
              width: width,
              height: 156,
              child: WinFlyoutSurface(
                child: WinWindowPreview(window: w, selected: selected),
              ),
            ),
          ),
        ),
      );
    }

    await t.pumpWidget(card());
    await t.pumpAndSettle();
    final element = t.element(find.byType(WinWindowThumbnail));
    await t.pumpWidget(card(selected: true));
    await t.pumpAndSettle();
    expect(t.element(find.byType(WinWindowThumbnail)), same(element));
    await t.tap(button('关闭窗口'));
    await t.pumpAndSettle();
    expect(w.closed, false);
    expect(w.minimized, true);
    w.title = '已改名';
    await t.pumpAndSettle();
    await t.tap(find.winText('已改名'));
    await t.pumpAndSettle();
    expect(w.active, true);
    await t.pumpWidget(card(width: 65));
    await t.pumpAndSettle();
    expect(button('关闭窗口'), findsNothing);
    allow.value = true;
    await t.pumpWidget(card());
    await t.pumpAndSettle();
    await t.tap(button('关闭窗口'));
    await t.pumpAndSettle();
    expect(w.closed, true);
    expect(find.byType(WinWindowThumbnail), findsNothing);
  });

  testWidgets('按需采样本窗口的绘制图层，最小化时截图不激活窗口，恢复并缩放后更新', (t) async {
    final w = open('窗口');
    expect(w.snapshot(), isNull);
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    final frame = w.snapshot()!;
    expect((frame.width, frame.height), (450, 320));
    frame.dispose();
    final small = w.snapshot(maxDimension: 225)!;
    expect((small.width, small.height), (225, 160));
    small.dispose();
    w.minimize();
    await t.pumpAndSettle();
    final previous = w.snapshot()!;
    expect((previous.width, previous.height), (450, 320));
    previous.dispose();
    expect(w.minimized, true);
    expect(manager.active, isNull);
    w.restore();
    w.setBounds(const Rect.fromLTWH(0, 0, 360, 260));
    await t.pumpAndSettle();
    final next = w.snapshot()!;
    expect((next.width, next.height), (360, 260));
    next.dispose();
    w.close();
    expect(w.snapshot(), isNull);
    await t.pumpAndSettle();
  });

  test('任务顺序与层叠顺序分开；始终置顶组仍接受普通窗口取得焦点', () {
    final a = open('A'), b = open('B', pinned: true), c = open('C');
    expect(manager.stack, [a, c, b]);
    expect(manager.active, c);
    expect(open('A'), same(a));
    expect(manager.windows, [a, b, c]);
    expect(manager.stack, [c, a, b]);
    b.alwaysOnTop = false;
    expect(manager.active, b);
    a.activate();
    expect(manager.stack, [c, b, a]);
    a.minimize();
    expect(manager.active, b);
    b.close();
    expect(manager.active, c);
    expect(manager.windows, [a, c]);
  });

  test('显示桌面两次仅还原可见窗口，保留贴靠与窗口状态', () {
    final a = open('A')..maximize();
    final b = open('B')..minimize();
    final c = open('C')..arrange(.right);
    manager.toggleDesktop();
    expect(manager.showingDesktop, isTrue);
    expect(manager.windows.every((w) => w.minimized), isTrue);
    expect(manager.active, isNull);
    manager.toggleDesktop();
    expect(manager.active, c);
    expect(b.minimized, isTrue);
    expect(a.maximized, isTrue);
    expect(c.mode, WinWindowMode.right);
    manager.toggleDesktop();
    b.activate();
    expect(manager.showingDesktop, isFalse);
    expect(a.minimized, isTrue);
    expect(manager.active, b);
  });

  test('工作区变小再放大不覆盖已保存尺寸；奇数宽度两侧贴靠不留空隙', () {
    final a = open('A'), b = open('B');
    const full = Size(801, 501);
    final saved = a.boundsFor(full);
    expect(a.boundsFor(const Size(180, 100)), const Rect.fromLTWH(0, 0, 180, 100));
    expect(a.boundsFor(full), saved);
    a.arrange(.left);
    b.arrange(.right);
    expect(a.boundsFor(full).right, b.boundsFor(full).left);
    expect(b.boundsFor(full).right, 801);
    a.maximize();
    a.minimize();
    a.restore();
    expect(a.maximized, isTrue);
    a.restore();
    expect(a.boundsFor(full), saved);
  });

  test('拦截关闭、强制结束与过期句柄均不会误关同名新窗口', () {
    var closed = 0;
    final old = manager.open(
      id: 'A',
      title: 'old',
      child: const SizedBox(),
      canClose: () => false,
      onClosed: () => closed++,
    );
    expect(old.close(), isFalse);
    expect(old.close(force: true), isTrue);
    final next = open('A');
    old.minimize();
    old.activate();
    old.title = 'wrong';
    expect(old.close(force: true), isFalse);
    expect(old.closed, isTrue);
    expect(manager.active, next);
    expect(manager['A']!.title, 'A');
    expect(closed, 1);
  });

  for (final aero in [false, true]) {
    testWidgets('标题栏双击最大化、还原、最小化、关闭：Aero=$aero', (tester) async {
      final w = open('标题');
      await tester.pumpWidget(host(aero: aero));
      await tester.pumpAndSettle();
      expect(tester.getSize(button('关闭')), const Size(46, 30));
      final title = tester.getCenter(find.winText('标题'));
      await tester.tapAt(title, kind: .mouse);
      await tester.pump(const .new(milliseconds: 80));
      expect(w.maximized, isFalse);
      final second = await tester.startGesture(title, kind: .mouse);
      expect(w.maximized, isTrue);
      await second.moveBy(const .new(28, 16));
      await second.up();
      await tester.pumpAndSettle();
      expect(w.maximized, isTrue);
      await tester.tap(button('还原'));
      await tester.pumpAndSettle();
      expect(w.mode, WinWindowMode.normal);
      await tester.tap(button('最小化'));
      await tester.pumpAndSettle();
      expect(w.minimized, isTrue);
      expect(find.winText('body 标题'), findsNothing);
      w.activate();
      await tester.pumpAndSettle();
      expect(find.winText('body 标题'), findsOne);
      await tester.tap(button('关闭'));
      await tester.pumpAndSettle();
      expect(manager.windows, isEmpty);
    });
  }

  testWidgets('客户区双击按下新开窗口，原窗口不抢回激活状态', (t) async {
    open(
      '目录',
      child: WinSelectionItem(onSelect: () {}, onOpen: () => open('文档'), child: const core.Text('项目')),
    );
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    final point = t.getCenter(find.byType(WinSelectionItem));
    await t.tapAt(point, kind: .mouse);
    await t.pump(const .new(milliseconds: 70));
    expect(manager.active?.id, '目录');
    final second = await t.startGesture(point, kind: .mouse);
    expect(manager.active?.id, '文档');
    await t.pump();
    await second.up();
    await t.pumpAndSettle();
    expect(manager.active?.id, '文档');
  });

  test('切换顺序是最近使用的快照，跨置顶分组与虚拟桌面，最小化不丢历史', () {
    final a = open('A', pinned: true);
    final b = open('B');
    final c = open('C');
    final first = manager.recent;
    expect(first, [c, b, a]);
    expect(manager.stack.last, a);
    a.activate();
    b.activate();
    c.activate();
    expect(manager.recent, [c, b, a]);
    final other = manager.createWorkspace();
    final d = open('D');
    expect(manager.recent, [d, c, b, a]);
    b.activate();
    c.minimize();
    expect(manager.recent, [b, d, c, a]);
    other.activate();
    expect(manager.recent, [d, b, c, a]);
    c.close();
    expect(manager.recent, [d, b, a]);
    expect(first, [c, b, a]);
    expect(WinWindowMode.normal.areaFor(const Size(643, 452)), isNull);
    expect(WinWindowMode.right.areaFor(const Size(643, 452)), const Rect.fromLTRB(321, 0, 643, 452));
  });

  test('重复定位不广播，解除最大化或移除排列记录仍各通知一次', () {
    final window = open('A');
    var changes = 0;
    manager.addListener(() => changes++);
    const rect = Rect.fromLTWH(40, 20, 400, 200);
    for (var i = 0; i < 20; i++) {
      window.setBounds(rect);
    }
    expect(changes, 1);
    window.maximize();
    window.setBounds(rect);
    expect(window.mode, WinWindowMode.normal);
    expect(changes, 3);

    const area = Size(800, 600);
    final desk = manager.currentWorkspace;
    expect(desk.arrange(.cascade, area), isTrue);
    final arranged = window.boundsFor(area);
    window.setBounds(arranged);
    expect(desk.lastLayout, isNull);
    window.setBounds(arranged);
    expect(changes, 5);
  });

  testWidgets('三窗口改名只更新自身标题栏，平移和松手复用所有窗框命令', (t) async {
    open('A');
    final middle = open('B');
    final front = open('C');
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    // 比较命令 Widget 而非 Element，避免把正常的元素复用误计为跳过构建。
    Set<WinCommandButton> commands() => t.widgetList<WinCommandButton>(button('关闭')).toSet();
    final before = commands();
    expect(before, hasLength(3));
    middle.title = '已改名';
    await t.pumpAndSettle();
    expect(find.winText('已改名'), findsOne);
    final renamed = commands();
    expect(renamed.intersection(before), hasLength(2));

    final mouse = await t.startGesture(const .new(250, 76), kind: .mouse);
    await mouse.moveBy(const .new(40, 25));
    await t.pump();
    expect(commands(), renamed);
    await mouse.up();
    await t.pumpAndSettle();
    expect(front.boundsFor(const .new(800, 600)).topLeft, const Offset(120, 85));
    expect(commands(), renamed);
  });

  testWidgets('移动只在释放时提交通知；贴靠再拖回；从右下角缩小到最小尺寸', (tester) async {
    final w = open('资源');
    var ticks = 0;
    manager.addListener(() => ticks++);
    final arranged = <WinWindowMode>[];
    await tester.pumpWidget(host(onSnap: (w) => arranged.add(w.mode)));
    await tester.pumpAndSettle();
    final pointer = await tester.startGesture(const Offset(250, 76), kind: PointerDeviceKind.mouse);
    await pointer.moveTo(const Offset(1, 220));
    await tester.pump();
    expect(ticks, 0);
    expect(arranged, isEmpty);
    await pointer.up();
    await tester.pumpAndSettle();
    expect(ticks, 1);
    expect(w.mode, WinWindowMode.left);
    await tester.dragFrom(const Offset(180, 14), const Offset(150, 150), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(w.mode, WinWindowMode.normal);
    const area = Size(800, 600);
    final original = w.boundsFor(area);
    expect(original.size, const Size(450, 320));
    await tester.dragFrom(original.bottomRight, const Offset(-300, -300), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(w.boundsFor(area).size, w.minimumSize);
    expect(w.boundsFor(area).topLeft, original.topLeft);
    w.arrange(.right);
    expect(arranged, [WinWindowMode.left]);
  });

  testWidgets('拖动标题栏四边越界仍跟随抓点，离开热区松手保留露出的位置', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(800, 600);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final w = open('文件', child: SizedBox.expand(key: key));
    final snaps = <WinWindowMode>[];
    var updates = 0;
    manager.addListener(() => updates++);
    await t.pumpWidget(host(onSnap: (w) => snaps.add(w.mode)));
    await t.pumpAndSettle();
    final client = find.byKey(key);
    final initial = t.getRect(client);
    final element = t.element(client);
    const start = Offset(250, 76);
    final mouse = await t.startGesture(start, kind: .mouse);
    for (final point in <Offset>[.new(1, 220), .new(799, 152), .new(400, 599), .new(432, 1), .new(90, 546)]) {
      await mouse.moveTo(point);
      await t.pump();
      expect(t.getRect(client), initial.shift(point - start), reason: '抓点 $point');
      expect(updates, 0);
    }
    final before = t.getRect(client);
    await mouse.up();
    await t.pumpAndSettle();
    expect(t.getRect(client), before);
    expect(t.element(client), same(element));
    expect(snaps, isEmpty);
    expect(updates, 1);
    const area = Size(800, 600);
    final saved = w.boundsFor(area);
    expect(saved, const Rect.fromLTWH(-80, 530, 450, 320));
    expect(w.boundsFor(const .new(390, 250)), const Rect.fromLTWH(0, 0, 390, 250));
    expect(w.boundsFor(area), saved);
    w.maximize();
    w.restore();
    expect(w.boundsFor(area), saved);
    expect(manager.currentWorkspace.arrange(.cascade, area), isTrue);
    expect(manager.currentWorkspace.undoArrangement(), isTrue);
    expect(w.boundsFor(area), saved);
    await t.pumpAndSettle();
    await t.dragFrom(const .new(90, 546), const .new(160, -470), kind: .mouse);
    await t.pumpAndSettle();
    expect(t.getRect(client), initial);
  });

  testWidgets('贴靠必须先触边；沿边轻微回移保留目标，远离后松手不贴靠', (t) async {
    final w = open('资源');
    final snaps = <WinWindowMode>[];
    await t.pumpWidget(host(onSnap: (w) => snaps.add(w.mode)));
    await t.pumpAndSettle();
    for (final x in [9, 18]) {
      w.setBounds(const .fromLTWH(80, 60, 450, 320));
      await t.pumpAndSettle();
      final mouse = await t.startGesture(const .new(250, 76), kind: .mouse);
      await mouse.moveTo(const .new(0, 238));
      await t.pump();
      await mouse.moveTo(.new(x.toDouble(), 192));
      await t.pump();
      await mouse.up();
      await t.pumpAndSettle();
      expect(w.mode, x == 9 ? WinWindowMode.left : WinWindowMode.normal);
    }
    // 再往回走，但未真正触边，不能误触发。
    await t.dragFrom(const .new(18, 192), const .new(-13, 50), kind: .mouse);
    await t.pumpAndSettle();
    expect(snaps, [WinWindowMode.left]);
    expect(w.mode, WinWindowMode.normal);
  });

  testWidgets('拖离最大化时按标题栏比例还原，指针取消和失活不提交临时位置', (t) async {
    final key = GlobalKey();
    final w = open('资源', child: SizedBox.expand(key: key));
    w.maximize();
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    final body = find.byKey(key);
    final before = t.getRect(body);
    final element = t.element(body);
    final mouse = await t.startGesture(const .new(400, 16), kind: .mouse);
    await mouse.moveTo(const .new(100, 252));
    await t.pump();
    expect(t.getRect(body).center.dx, closeTo(100, .0001));
    expect(button('最大化'), findsOne);
    await mouse.moveTo(const .new(0, 146));
    await t.pump();
    await mouse.cancel();
    await t.pumpAndSettle();
    expect(t.getRect(body), before);
    expect(t.element(body), same(element));
    expect(button('还原'), findsOne);
    final next = await t.startGesture(const .new(400, 16), kind: .mouse);
    await next.moveTo(const .new(799, 246));
    await t.pump();
    manager.deactivate();
    await t.pumpAndSettle();
    await next.up();
    expect(w.mode, WinWindowMode.maximized);
    expect(t.getRect(body), before);
    expect(manager.active, isNull);
  });

  testWidgets('关闭贴靠后仍可越界；拉伸贴边的最小窗口和露出的角不会丢掉标题栏', (t) async {
    const area = Size(800, 600);
    final w = open('资源');
    w.setBounds(const .fromLTWH(80, 60, 280, 140));
    await t.pumpWidget(host(snap: false));
    await t.pumpAndSettle();
    await t.dragFrom(const .new(150, 76), const .new(-80.4, 0), kind: .mouse);
    await t.pumpAndSettle();
    expect(w.boundsFor(area).left, closeTo(-.4, .0001));
    await t.dragFrom(const .new(0, 105), const .new(100, 0), kind: .mouse);
    await t.pumpAndSettle();
    expect(w.boundsFor(area).size, w.minimumSize);
    w.setBounds(const .fromLTWH(80, 60, 450, 320));
    await t.pumpAndSettle();
    await t.dragFrom(const .new(150, 76), const .new(650, 460), kind: .mouse);
    await t.pumpAndSettle();
    final rect = w.boundsFor(area);
    expect(rect.right, greaterThan(area.width));
    expect(rect.bottom, greaterThan(area.height));
    await t.dragFrom(rect.topLeft, const .new(155, 155), kind: .mouse);
    await t.pumpAndSettle();
    final resized = w.boundsFor(area);
    expect(resized.bottomRight, rect.bottomRight);
    expect(resized.left, lessThan(area.width));
    expect(resized.top, greaterThan(rect.top), reason: '允许缩小越界后的窗体，不能把最小尺寸套在露出的部分上');
    expect(resized.top + w.titleBar.height, lessThanOrEqualTo(area.height));
    expect(w.mode, WinWindowMode.normal);
  });

  testWidgets('窗口的图层只按需生成缩略图，最小化时不会重复挂载客户区', (tester) async {
    final contentKey = GlobalKey();
    final w = open('预览', child: SizedBox(key: contentKey));
    final preview = ValueNotifier(false);
    addTearDown(preview.dispose);
    await tester.pumpWidget(
      host(
        thumbnail: Positioned(
          width: 220,
          height: 140,
          child: ValueListenableBuilder(
            valueListenable: preview,
            builder: (context, value, _) => value ? WinWindowThumbnail(window: w) : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final body = contentKey.currentContext;
    for (final minimized in [false, true]) {
      if (minimized) w.minimize();
      preview.value = true;
      await tester.pumpAndSettle();
      final image = tester
          .widget<RawImage>(find.descendant(of: find.byType(WinWindowThumbnail), matching: find.byType(RawImage)))
          .image!;
      expect(image.width, 450);
      expect(image.height, 320);
      expect(contentKey.currentContext, same(body));
      preview.value = false;
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Esc 取消贴靠预览，Alt+空格打开本窗口菜单并执行命令', (tester) async {
    final w = open('文档');
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(const Offset(230, 76), kind: PointerDeviceKind.mouse);
    await drag.moveTo(const Offset(2, 2));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await drag.up();
    await tester.pumpAndSettle();
    expect(w.mode, WinWindowMode.normal);
    expect(w.boundsFor(const Size(800, 600)), const Rect.fromLTWH(80, 60, 450, 320));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is core.Text && w.data == '最大化(X)'));
    await tester.pumpAndSettle();
    expect(w.maximized, isTrue);
  });

  testWidgets('后台窗口晚到的焦点请求不能清空前台编辑器和桌面快捷键的焦点路径', (t) async {
    final back = FocusNode();
    final front = FocusNode();
    addTearDown(back.dispose);
    addTearDown(front.dispose);
    await t.pumpWidget(host());
    open(
      '后台',
      child: Focus(focusNode: back, autofocus: true, child: const core.Text('B')),
    );
    final w = open(
      '编辑器',
      child: Builder(
        builder: (context) {
          WidgetsBinding.instance.addPostFrameCallback((_) => front.requestFocus());
          return WinInput(focusNode: front);
        },
      ),
    );
    await t.pumpAndSettle();
    expect(front.hasPrimaryFocus, isTrue);
    back.requestFocus();
    await t.pumpAndSettle();
    expect(w.active, isTrue);
    expect(back.hasFocus, isFalse);
    expect(front.hasPrimaryFocus, isTrue);
    t.testTextInput.enterText('继续编辑');
    await t.pumpAndSettle();
    expect(t.state<InputState>(find.byType(WinInput)).text, '继续编辑');
  });

  testWidgets('同帧打开两扇窗口，首次点击非活动窗口的输入框即可输入且不会被旧焦点夺回', (t) async {
    final input = FocusNode();
    addTearDown(input.dispose);
    final a = open(
      'A',
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 168, child: WinInput(focusNode: input)),
      ),
    );
    final b = open('B', position: const Offset(310, 100));
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    expect(manager.active, same(b));
    expect(input.hasFocus, isFalse);
    await t.tap(find.byType(WinInput), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(manager.active, same(a));
    expect(input.hasPrimaryFocus, isTrue);
    t.testTextInput.enterText('可编辑');
    await t.pumpAndSettle();
    expect(t.state<InputState>(find.byType(WinInput)).text, '可编辑');
    b.activate();
    await t.pumpAndSettle();
    expect(input.hasFocus, isFalse);
    a.minimize();
    await t.pumpAndSettle();
    expect(input.canRequestFocus, isFalse);
    // 最小化期间其他任务的变化也会令宿主重建。
    b.title = 'B 已保存';
    await t.pumpAndSettle();
    a.restore();
    await t.pumpAndSettle();
    expect(input.canRequestFocus, isTrue);
    expect(input.hasPrimaryFocus, isTrue);
    t.testTextInput.enterText('还原后编辑');
    await t.pumpAndSettle();
    expect(t.state<InputState>(find.byType(WinInput)).text, '还原后编辑');
    await t.tapAt(const Offset(768, 556));
    await t.pumpAndSettle();
    expect(manager.active, isNull);
    expect(input.hasFocus, isFalse);
  });

  testWidgets('文档栏代替标题但保留拖动空白；极窄视口回退到窗口名', (t) async {
    const title = '文档 — 编辑器';
    final window = manager.open(
      id: 'documents',
      title: title,
      titleBar: const WinTitleBarStyle(height: 36, showIcon: false, showTitle: false),
      position: const Offset(54, 62),
      size: const Size(620, 320),
      caption: const WinDocumentTabs<int>(tabs: [TabItem(value: 1, label: '文档')]),
      child: const core.Text('正文'),
    );
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    expect(find.winText(title), findsNothing);
    expect(find.byType(WinDocumentTabs<int>), findsOne);
    final gesture = await t.startGesture(const Offset(400, 77), kind: PointerDeviceKind.mouse);
    await gesture.moveBy(const Offset(20, 35));
    await gesture.up();
    await t.pumpAndSettle();
    expect(window.boundsFor(const Size(800, 600)).topLeft, const Offset(74, 97));
    await t.binding.setSurfaceSize(const Size(180, 350));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpAndSettle();
    expect(find.winText(title), findsOne);
    expect(find.byType(WinDocumentTabs<int>), findsNothing);
  });

  testWidgets('焦点只在前台窗口；最小化保留内容，Alt+F4 只关闭当前窗口', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final a = open(
      'A',
      child: Focus(focusNode: focus, autofocus: true, child: const core.Text('表单内容')),
    );
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final element = tester.element(find.winText('表单内容'));
    expect(focus.hasFocus, isTrue);
    final b = open('B', position: const Offset(290, 140));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    await tester.tapAt(const Offset(100, 130));
    await tester.pumpAndSettle();
    expect(manager.active, a);
    a.minimize();
    await tester.pumpAndSettle();
    expect(manager.active, b);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f4);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(b.closed, isTrue);
    a.activate();
    await tester.pumpAndSettle();
    expect(tester.element(find.winText('表单内容')), same(element));
    expect(focus.hasFocus, isTrue, reason: '恢复后继续接收客户区的按键');
    await tester.tapAt(const Offset(760, 540));
    await tester.pumpAndSettle();
    expect(manager.active, isNull);
  });
}
