import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart' as core show Div, Text;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Table;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/pixels.dart';

void main() {
  Widget host(Widget child) {
    Components.instance = const WinComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xff0078d4),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (context, child) => ThemeModeProvider(
          data: const ThemeModeData(brightness: .light),
          child: child!,
        ),
        home: Center(child: child),
      ),
    );
  }

  Finder title(String value) => find.byWidgetPredicate((w) => w is core.Div && w.child == value);

  testWidgets('命令链接整行可按、说明换行、键盘和语义共享一个入口，禁用不触发', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var hits = 0;
    Future<void> mount(bool enabled) => t.pumpWidget(
      host(
        SizedBox(
          width: 214,
          child: WinCommandLink(
            title: '保留两者',
            note: '自动重命名副本，目标中的文件不变。',
            focusNode: focus,
            onPressed: enabled ? () => hits++ : null,
          ),
        ),
      ),
    );
    await mount(true);
    await t.pump();
    expect(find.semantics.byLabel('保留两者，自动重命名副本，目标中的文件不变。'), findsOne);
    final rect = t.getRect(find.byType(WinCommandLink));
    expect(rect.width, 214);
    expect(rect.height, greaterThan(65));
    await t.tapAt(rect.bottomRight - const Offset(5, 6));
    await t.pump();
    expect(hits, 1);
    focus.requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(hits, 2);
    await mount(false);
    await t.tapAt(rect.center);
    await t.pump();
    expect(hits, 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('文字对话框初值全选、校验不退出、继续输入后提交，Esc 不写入', (t) async {
    final results = <String?>[];
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => Button(
            onTap: (_) async => results.add(
              await WinDialog.prompt(
                context,
                title: '重命名',
                message: '请输入名称',
                initialValue: '桌面 2',
                validate: (value) => value == '占用' ? '名称已被占用' : null,
              ),
            ),
            child: '打开',
          ),
        ),
      ),
    );
    await t.tap(find.byType(Button));
    await t.pumpAndSettle();
    final input = t.state<InputState>(find.byType(Input));
    expect(input.selection.textInside(input.text), '桌面 2');
    t.testTextInput.enterText('占用');
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(find.winText('名称已被占用'), findsOneWidget);
    expect(input.text, '占用');
    expect(t.testTextInput.hasAnyClients, true);
    t.testTextInput.enterText('  工作  ');
    await t.pumpAndSettle();
    expect(find.winText('名称已被占用'), findsNothing);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(results, ['工作']);
    await t.tap(find.byType(Button));
    await t.pumpAndSettle();
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(results, ['工作', null]);
  });

  testWidgets('目录树单击选中、第二次按下即展开，键盘可收放，过长目录只创建可见行', (t) async {
    final focus = FocusNode();
    final controller = TreeController(
      focusNode: focus,
      items: [
        TreeItem(
          value: 'root',
          label: '此电脑',
          children: [for (var i = 0; i < 200; i++) TreeItem(value: i, label: '目录$i')],
        ),
      ],
    );
    addTearDown(focus.dispose);
    addTearDown(controller.dispose);
    Object? picked;
    await t.pumpWidget(
      host(
        SizedBox(
          width: 230,
          height: 280,
          child: Tree(
            controller: controller,
            event: TreeEvent(onSelected: (node) => picked = node.value),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final root = t.getCenter(title('此电脑'));
    await t.tapAt(root, kind: .mouse);
    await t.pump(const .new(milliseconds: 70));
    expect(picked, 'root');
    expect(controller.expandedKeys, isEmpty);
    final second = await t.startGesture(root, kind: .mouse);
    expect(controller.expandedKeys, contains('root'));
    await second.up();
    await t.pumpAndSettle();
    expect(controller.expandedKeys, contains('root'));
    focus.requestFocus();
    await t.pump();
    await t.sendKeyEvent(.arrowLeft);
    await t.pumpAndSettle();
    expect(controller.expandedKeys, isEmpty);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(controller.expandedKeys, contains('root'));
    expect(title('目录0'), findsOne);
    expect(title('目录199'), findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    expect(picked, 0);
  });

  testWidgets('可排序表头、第二次按下即打开、拖动列宽、键盘定位及 500 行虚拟视口', (t) async {
    final focus = FocusNode();
    final table = TableController(
      rowKey: 'id',
      sortRequired: true,
      focusNode: focus,
      headerCellBuilder: WinDetailsHeader.buildCell,
      data: [
        for (var i = 0; i < 500; i++) {'id': i, 'title': '项目$i', 'size': 500 - i},
      ],
      columns: const [
        TableColumn(key: 'name', prop: 'title', title: '名称', initialSortAscending: true, width: 210),
        TableColumn(
          key: 'size',
          prop: 'size',
          title: '大小',
          initialSortAscending: true,
          width: 140,
          align: TextAlign.right,
        ),
      ],
    );
    addTearDown(focus.dispose);
    addTearDown(table.dispose);
    final taps = <int>[];
    final opened = <Object?>[];
    await t.pumpWidget(
      host(
        SizedBox(
          width: 480,
          height: 290,
          child: Table(
            controller: table,
            event: TableEvent(
              onRowTap: (row) => taps.add(row.rowKey as int),
              onRowDoubleTap: (row) => opened.add(row.rowKey),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(title('项目0'), findsOne);
    expect(title('项目499'), findsNothing);
    await t.tap(find.winText('大小'));
    await t.pumpAndSettle();
    expect(table.sortState?.ascending, true);
    expect(title('项目499'), findsOne);
    final row = t.getCenter(title('项目499'));
    await t.tapAt(row, kind: .mouse);
    await t.pump(const .new(milliseconds: 70));
    expect(taps, [499]);
    expect(opened, isEmpty);
    final second = await t.startGesture(row, kind: .mouse);
    expect(opened, [499]);
    await second.up();
    await t.pumpAndSettle();
    expect(opened, [499]);
    expect(taps, [499]);
    focus.requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    expect(table.currentRowKey, 498);
    final view = t.getRect(find.byType(Table));
    await t.dragFrom(view.topLeft + const Offset(208, 15), const Offset(38, 0), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(table.columnWidths['name'], greaterThan(225));
    await t.sendKeyEvent(LogicalKeyboardKey.end);
    await t.pumpAndSettle();
    expect(table.currentRowKey, 0);
    expect(title('项目0'), findsOne);
  });

  testWidgets('分隔条拖到限幅之外仍保持调宽光标，松手再激活指针下的正文', (t) async {
    var width = 200.0, enters = 0;
    await t.pumpWidget(
      host(
        SizedBox(
          width: 600,
          height: 300,
          child: StatefulBuilder(
            builder: (context, setState) => WinSplitView(
              extent: width,
              onChanged: (value) => setState(() => width = value),
              pane: const SizedBox.expand(),
              child: Column(
                children: [
                  for (var i = 0; i < 30; i++)
                    MouseRegion(
                      cursor: SystemMouseCursors.text,
                      onEnter: (_) => enters++,
                      child: const SizedBox(width: double.infinity, height: 10),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final point = t.getCenter(find.byType(WinSplitter));
    final mouse = await t.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    final tracker = t.binding.mouseTracker;
    await mouse.addPointer(location: point);
    await t.pump();
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.resizeLeftRight);
    await mouse.down(point);
    // 超过可拖宽度后，指针与手柄分离，依次穿过正文的 30 行。
    for (var row = 0; row < 30; row++) {
      await mouse.moveTo(point + Offset(330, row * 10.0 - 145));
      await t.pump();
    }
    expect(width, 459);
    expect(enters, 0);
    expect(tracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
    await mouse.up();
    await t.pump();
    expect(enters, 1);
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.text);
  });

  testWidgets('独立调整手柄垂直反向拖动、限幅、撤销和键盘微调；不同位置不误认成双击', (t) async {
    var height = 130.0;
    await t.pumpWidget(
      host(
        SizedBox(
          width: 420,
          child: StatefulBuilder(
            builder: (context, setState) => WinSplitter(
              axis: Axis.vertical,
              trailing: true,
              minimum: 96,
              maximum: 154,
              resetExtent: 120,
              extent: height,
              onChanged: (v) => setState(() => height = v),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final handle = find.byType(WinSplitter);
    final center = t.getCenter(handle);
    expect(t.getSize(handle), const Size(420, 5));
    final drag = await t.startGesture(center, kind: PointerDeviceKind.mouse);
    await drag.moveBy(const Offset(0, 19));
    await t.pump();
    expect(height, 111);
    await drag.moveBy(const Offset(0, -63));
    expect(height, 154);
    await drag.cancel();
    await t.pumpAndSettle();
    expect(height, 130);
    await t.tapAt(center);
    await t.pump(const Duration(milliseconds: 60));
    await t.tapAt(center + const Offset(40, 0));
    expect(height, 130);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    expect(height, 126);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(height, 146);
  });

  testWidgets('分栏拖动仅改变首选宽度，窗口收窄时保留客户区并可双击复位', (t) async {
    var width = 200.0;
    Widget stage(double total) => host(
      SizedBox(
        width: total,
        height: 300,
        child: StatefulBuilder(
          builder: (context, setState) => WinSplitView(
            extent: width,
            resetExtent: 200,
            onChanged: (v) => setState(() => width = v),
            pane: const SizedBox.expand(key: ValueKey('pane')),
            child: const SizedBox.expand(key: ValueKey('body')),
          ),
        ),
      ),
    );
    await t.pumpWidget(stage(600));
    await t.pumpAndSettle();
    final pane = find.byKey(const ValueKey('pane'));
    await t.dragFrom(t.getRect(pane).centerRight, const Offset(66, 0), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(width, 266);
    await t.pumpWidget(stage(310));
    await t.pumpAndSettle();
    expect(t.getSize(pane).width, 169);
    expect(width, 266);
    await t.pumpWidget(stage(600));
    await t.pumpAndSettle();
    final edge = t.getRect(pane).centerRight;
    await t.tapAt(edge, kind: .mouse);
    await t.pump(const .new(milliseconds: 90));
    expect(width, 266);
    final reset = await t.startGesture(edge, kind: .mouse);
    expect(width, 200);
    await t.pump();
    await reset.moveBy(const .new(20, 0));
    await reset.up();
    expect(width, 200);
  });

  testWidgets('路径压缩保留末级，双箭头与下一级菜单可分别导航，空白可切换编辑', (t) async {
    var target = '';
    Widget page(double width) => host(
      SizedBox(
        width: width,
        child: WinBreadcrumb(
          leading: const WinIcon(.folder),
          onEdit: () => target = '编辑',
          items: [
            for (final name in ['此电脑', '文档', '最后一级'])
              WinBreadcrumbItem(
                label: name,
                onPressed: () => target = name,
                children: [MenuItem(title: '下一级', onPressed: () => target = '下一级')],
              ),
          ],
        ),
      ),
    );
    Finder menu(String label) => find.byWidgetPredicate((w) => w is WinMenuButton && w.semanticLabel == label);
    Finder command(String value) => find.byWidgetPredicate((w) => w is core.Text && w.data == value);
    await t.pumpWidget(page(156));
    await t.pumpAndSettle();
    expect(find.winText('此电脑'), findsNothing);
    expect(find.winText('最后一级'), findsOne);
    await t.tap(menu('上级位置'));
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(command('此电脑')));
    await t.pumpAndSettle();
    expect(target, '此电脑');
    await t.tap(menu('展开最后一级'));
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(command('下一级')));
    await t.pumpAndSettle();
    expect(target, '下一级');
    await t.pumpWidget(page(560));
    await t.pumpAndSettle();
    expect(menu('上级位置'), findsNothing);
    await t.tap(find.winText('文档'));
    await t.pumpAndSettle();
    expect(target, '文档');
    await t.tapAt(t.getRect(find.byType(WinBreadcrumb)).centerRight - const Offset(6, 0));
    await t.pumpAndSettle();
    expect(target, '编辑');
    for (final width in [96.0, 64.0, 20.0, 4.0]) {
      await t.pumpWidget(page(width));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(menu('上级位置'), findsOne);
    }
  });

  testWidgets('属性表保持独立滚动页和底栏，Ctrl+Tab 跳过禁用页，应用失败不关闭、成功可取消', (t) async {
    final results = <bool?>[];
    var valid = false, changes = 0;
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => Button(
            child: '打开属性',
            onTap: (_) async => results.add(
              await WinDialog.show<bool>(
                context,
                width: 360,
                builder: (_) => WinPropertySheet<int>(
                  title: '文档 属性',
                  height: 248,
                  onApply: () {
                    if (valid) changes++;
                    return valid;
                  },
                  tabs: const [
                    TabItem(
                      value: 0,
                      label: core.Text('常规'),
                      child: SizedBox(height: 700, child: core.Text('项目位置')),
                    ),
                    TabItem(value: 1, label: core.Text('共享'), disabled: true),
                    TabItem(value: 2, label: core.Text('详细信息'), child: core.Text('文件信息')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);
    await t.tap(button('打开属性'));
    await t.pumpAndSettle();
    final before = t.getRect(button('确定'));
    final start = t.getTopLeft(find.winText('项目位置'));
    await t.dragFrom(start + const Offset(35, 144), const Offset(0, -124));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.winText('项目位置')).dy, lessThan(start.dy - 50));
    expect(t.getRect(button('确定')), before);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pumpAndSettle();
    expect(find.winText('文件信息'), findsOneWidget);
    expect(find.winText('项目位置'), findsNothing);
    await t.tap(button('确定'));
    await t.pumpAndSettle();
    expect(results, isEmpty);
    valid = true;
    await t.tap(button('应用(A)'));
    await t.pumpAndSettle();
    expect(changes, 1);
    expect(results, isEmpty);
    await t.tap(button('取消'));
    await t.pumpAndSettle();
    expect(results, [false]);
    expect(changes, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('四分之一的容量圆环从上方顺时针填充，内部、外侧和四个角保持透明', (t) async {
    await t.pumpWidget(
      host(
        const Progress.circle(
          max: 1,
          value: .25,
          strokeWidth: 10,
          color: Color(0xff225588),
          trackColor: Color(0xffdddddd),
          style: .new(width: 80, height: 80),
        ),
      ),
    );
    final target = find.descendant(of: find.byType(Progress), matching: find.byType(CustomPaint));
    final picture = ui.PictureRecorder();
    final canvas = Canvas(picture)..translate(4, 4);
    t.widget<CustomPaint>(target).painter!.paint(canvas, t.getSize(target));
    final recording = picture.endRecording();
    final image = recording.toImageSync(88, 88);
    final data = await t.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba));
    image.dispose();
    recording.dispose();
    int pixel(int x, int y) => data!.getUint32((y * 88 + x) * 4);
    expect(pixel(68, 19), 0x225588ff);
    expect(pixel(19, 19), 0xddddddff);
    expect(pixel(68, 68), 0xddddddff);
    expect(pixel(19, 68), 0xddddddff);
    for (final x in [4, 44, 83]) {
      expect(pixel(x, 0), 0);
      expect(pixel(x, 87), 0);
    }
    expect(pixel(44, 44), 0);
    for (final x in [4, 83]) {
      for (final y in [4, 83]) {
        expect(pixel(x, y), 0);
      }
    }
  });

  testWidgets('圆环在定量、等待态和关闭动画之间切换，只在等待时调度帧', (t) async {
    Widget ring(double? value, {bool disable = false}) => host(
      MediaQuery(
        data: MediaQueryData(disableAnimations: disable),
        child: core.Div(
          semantics: .new(mergeDescendants: true, label: '已用空间'),
          child: Progress.circle(max: 1, value: value, strokeWidth: 7, style: .new(width: 60, height: 60)),
        ),
      ),
    );
    await t.pumpWidget(ring(.378));
    await t.pumpAndSettle();
    final target = find.byType(Progress);
    expect(t.getSemantics(target).getSemanticsData().label, '已用空间');
    expect(t.getSemantics(target).getSemanticsData().value, '38%');
    expect(t.getSize(target), const Size.square(60));
    expect(t.hasRunningAnimations, isFalse);
    await t.pumpWidget(ring(null));
    await t.pump(const Duration(milliseconds: 240));
    expect(t.hasRunningAnimations, isTrue);
    expect(t.getSemantics(target).getSemanticsData().value, '进行中');
    await t.pumpWidget(ring(null, disable: true));
    await t.pumpAndSettle();
    expect(t.hasRunningAnimations, isFalse);
    await t.pumpWidget(ring(1));
    await t.pumpAndSettle();
    expect(t.getSemantics(target).getSemanticsData().value, '100%');
    expect(t.takeException(), isNull);
  });

  testWidgets('进度精确反映可用宽度与文字方向，不定进度在关闭动画时停止调度', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    const ink = 0x395ea4, track = 0xe6e6e6;
    Widget page(double? value, {bool rtl = false, bool disabled = false}) => host(
      MediaQuery(
        data: .new(disableAnimations: disabled),
        child: Directionality(
          textDirection: rtl ? .rtl : .ltr,
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 202,
              child: core.Div(
                semantics: .new(mergeDescendants: true, label: '本地磁盘'),
                child: Progress(max: 1, value: value, color: const .new(0xff395ea4)),
              ),
            ),
          ),
        ),
      ),
    );
    // 检查真正画出的 200 像素内槽，而不是某个实现节点的布局宽度。
    Future<void> checkRange(int from, int to) async {
      final pixels = await Pixels.read(t, key);
      expect(pixels.width, 202);
      for (var x = 1; x <= 200; x++) {
        pixels.check(x, 6, x >= from && x < to ? ink : track);
      }
    }

    await t.pumpWidget(page(.25));
    await t.pumpAndSettle();
    await checkRange(1, 51);
    await t.pumpWidget(page(.75, rtl: true));
    await t.pumpAndSettle();
    await checkRange(51, 201);
    await t.pumpWidget(page(null));
    await t.pump(const .new(milliseconds: 270));
    final start = await Pixels.read(t, key);
    start.check(20, 6, ink);
    start.check(70, 6, track);
    await t.pump(const .new(milliseconds: 270));
    final moved = await Pixels.read(t, key);
    moved.check(20, 6, track);
    moved.check(70, 6, ink);
    await t.pumpWidget(page(null, disabled: true));
    await t.pumpAndSettle();
    await checkRange(67, 135);
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('旧选择面的读屏动作不能重新打开已被回收或替换的项目', (t) async {
    final log = <String>[];
    Widget item(String name, {bool open = true}) => host(
      WinSelectionItem(
        onSelect: () => log.add(name),
        onOpen: open ? () => log.add('打开$name') : null,
        child: core.Text(name),
      ),
    );
    VoidCallback action() => t
        .widget<core.Div>(find.descendant(of: find.byType(WinSelectionItem), matching: find.byType(core.Div)).first)
        .semantics!
        .properties
        .onTap!;

    await t.pumpWidget(item('甲'));
    final open = action();
    open();
    await t.pumpWidget(item('乙', open: false));
    open();
    final select = action();
    select();
    await t.pumpWidget(const SizedBox());
    select();
    expect(log, ['打开甲', '乙']);
  });

  testWidgets('图标选择面首击立即选中，双击才打开，右键只发菜单位置', (t) async {
    final log = <String>[];
    Offset? menu;
    await t.pumpWidget(
      host(
        SizedBox(
          width: 108,
          height: 90,
          child: WinSelectionItem(
            onSelect: () => log.add('选中'),
            onOpen: () => log.add('打开'),
            onContextMenu: (v) => menu = v,
            child: const Row(children: [WinIcon(.document), SizedBox(width: 4), core.Text('文档')]),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final point = t.getCenter(find.byType(WinSelectionItem));
    expect(t.getCenter(find.winText('文档')).dy, closeTo(point.dy, .5));
    expect(t.getCenter(find.byType(WinIcon)).dy, closeTo(point.dy, .5));
    await t.tapAt(point, kind: PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 70));
    expect(log, ['选中']);
    final second = await t.startGesture(point, kind: .mouse);
    expect(log, ['选中', '打开']);
    await t.pump(const .new(milliseconds: 380));
    await second.up();
    expect(log, ['选中', '打开']);
    await t.tapAt(point, kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
    await t.pumpAndSettle();
    expect(menu, point);
    expect(log, ['选中', '打开']);
  });

  testWidgets('月历翻页不提交日期，跨年与闰日的星期列正确', (t) async {
    var date = DateTime(2024, 2, 1);
    DateTime? visible;
    await t.pumpWidget(
      host(
        SizedBox(
          width: 332,
          child: StatefulBuilder(
            builder: (context, setState) => core.Div(
              style: .new(vars: {Tokens.picker: WinPickerThemeData(today: date)}),
              child: WinCalendar(
                value: date,

                onMonthChanged: (v) => visible = v,
                onChanged: (v) => setState(() => date = v),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Finder day(String value) => find.byKey(ValueKey(value));
    expect(t.getCenter(day('2024年2月29日')).dx, t.getCenter(day('2024年2月1日')).dx);
    await t.tap(day('2024年2月29日'));
    await t.pumpAndSettle();
    expect(date, DateTime(2024, 2, 29));
    await t.tap(find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == '下一页'));
    await t.pumpAndSettle();
    expect(visible, DateTime(2024, 3));
    expect(date, DateTime(2024, 2, 29));
    await t.tap(day('2024年3月1日'));
    await t.pumpAndSettle();
    expect(date, DateTime(2024, 3));
  });

  testWidgets('对话框 Esc 取消，拖动后点击确认仍能返回结果', (t) async {
    bool? result;
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => Button(
            onTap: (_) async {
              result = await WinDialog.confirm(context, title: '覆盖', message: '是否保存文件？');
            },
            child: '提问',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(title('提问'));
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(result, false);
    await t.tap(title('提问'));
    await t.pumpAndSettle();
    final original = t.getCenter(title('确定'));
    await t.drag(find.winText('覆盖'), const .new(120, 150), kind: .mouse);
    await t.pumpAndSettle();
    expect(t.getCenter(title('确定')), original + const Offset(120, 150));
    final confirm = t.widget<Button>(find.byWidgetPredicate((w) => w is Button && w.child == '确定'));
    await t.tap(title('确定'));
    // 同一帧内还可能收到键盘或辅助技术的激活，不应关闭底下的页面。
    confirm.onTap!(.new(globalPosition: .zero, localPosition: .zero));
    await t.pumpAndSettle();
    expect(result, true);
    expect(title('提问'), findsOne);
    confirm.onTap!(.new(globalPosition: .zero, localPosition: .zero));
    expect(t.takeException(), isNull);
  });

  testWidgets('文件视图获得有界正文，滚动内部列表时标题栏与命令不移动', (t) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => Button(
            onTap: (_) => WinDialog.show<void>(
              context,
              builder: (context) => WinDialog(
                title: '浏览文件夹',
                scrollable: false,
                actions: [Button(onTap: (_) => Navigator.pop(context), child: '选择')],
                child: ListView.builder(
                  controller: scroll,
                  itemCount: 90,
                  itemExtent: 30,
                  itemBuilder: (_, i) => core.Text('目录 $i'),
                ),
              ),
            ),
            child: '打开',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(title('打开'));
    await t.pumpAndSettle();
    final before = t.getRect(title('选择'));
    final top = t.getRect(find.winText('浏览文件夹'));
    expect(scroll.position.viewportDimension, inExclusiveRange(0, before.top - top.bottom));
    await t.drag(find.byType(ListView), const Offset(0, -180));
    await t.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(t.getRect(find.winText('浏览文件夹')), top);
    expect(t.getRect(title('选择')), before);
    await t.tap(title('选择'));
    await t.pumpAndSettle();
    expect(find.byType(WinDialog), findsNothing);
  });

  testWidgets('窄屏对话框遵守安全边界，只有允许取消时点击外侧才会关闭', (t) async {
    t.view.physicalSize = const Size(360, 480);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var dismissible = false;
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => Button(
            onTap: (_) {
              WinDialog.show<void>(
                context,
                dismissible: dismissible,
                builder: (_) => const WinDialog(title: '属性', child: core.Text('文件属性')),
              );
            },
            child: '查看',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final dialog = find.byType(WinDialog);
    await t.tap(title('查看'));
    await t.pumpAndSettle();
    expect(t.getSize(dialog).width, 340);
    await t.drag(find.winText('属性'), const .new(-200, -400), kind: .mouse);
    await t.pumpAndSettle();
    expect(t.getTopLeft(dialog), const Offset(10, 10));
    await t.tapAt(const Offset(40, 418));
    await t.pumpAndSettle();
    expect(dialog, findsOne);
    await t.tap(find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == '关闭'));
    await t.pumpAndSettle();
    expect(dialog, findsNothing);
    dismissible = true;
    await t.tap(title('查看'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(40, 418));
    await t.pumpAndSettle();
    expect(dialog, findsNothing);
  });
}
