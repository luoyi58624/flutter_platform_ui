import 'package:core_widgets/base_widgets.dart'
    show App, Button, Components, Divider, ListGroup, ListTile;
import 'package:core_widgets/cores.dart'
    show Div, DivElement, EventEngin, RenderDiv, Scroll, ScrollState;
import 'package:docs/examples/div/basic.dart' show divBasic, rectangles;
import 'package:docs/examples/div/breakpoint.dart' show divBreakpoint;
import 'package:docs/examples/div/choice.dart' show divChoice;
import 'package:docs/examples/div/disabled.dart' show divDisabled;
import 'package:docs/examples/div/engines.dart' show EnginesExample;
import 'package:docs/examples/div/live.dart' show divLive;
import 'package:docs/examples/div/overflow.dart' show divOverflow;
import 'package:docs/examples/div/theme.dart' show divTheme;
import 'package:docs/examples/event/drag.dart' show eventDrag;
import 'package:docs/examples/event/keyboard.dart' show eventKeyboard;
import 'package:docs/examples/event/propagation.dart' show eventPropagation;
import 'package:docs/examples/event/relay.dart' show eventRelay;
import 'package:docs/examples/event/scale.dart' show eventScale;
import 'package:docs/examples/event/tap.dart' show eventTap;
import 'package:docs/examples/event/wheel.dart' show eventWheel;
import 'package:docs/examples/host.dart';
import 'package:docs/gallery.dart';
import 'package:docs/preview.g.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart'
    show
        AndroidAppBar,
        AndroidBottomTabBar,
        AndroidComponents,
        AndroidForm,
        AndroidIconButton,
        AndroidInput,
        AndroidSwitch,
        AndroidVersion,
        InputState;
import 'package:win_ui/win_ui.dart'
    show WinComponents, WinInput, WinTaskButton, WinTextEditor;

void main() {
  Finder label(Object value) => find.byWidgetPredicate(
    (w) => (w is Div && w.child == value) || (w is BoxLabel && w.text == value),
  );

  Future<void> preview(WidgetTester tester, Widget child) =>
      tester.pumpWidget(Directionality(textDirection: .ltr, child: child));

  // 按 el_docs 的实际内边距限制预览，避免浏览器里出现底部溢出。
  Future<void> webPreview(WidgetTester tester, String id) {
    final entry = exampleIndex.singleWhere((e) => e.id == id);
    Components.instance = ExampleGallery.componentsFor(id);
    final previewBox = Center(
      child: SizedBox(
        width: 280,
        height: entry.preview.size!.height,
        child: Padding(padding: const .all(24), child: entry.build()),
      ),
    );
    // Div 等独立样例无需应用根样式；三端样例按各自 main 安装一次 App。
    return preview(
      tester,
      Components.instance.runtimeType == Components
          ? previewBox
          : App(child: previewBox),
    );
  }

  testWidgets('独立目录按需进入示例，返回后释放上一个节点', (tester) async {
    Components.instance = const .new();
    await tester.pumpWidget(const App(child: ExampleGallery()));
    expect(find.byWidget(rectangles), findsNothing);
    expect(find.byType(InputBox), findsNothing);
    await tester.tap(label('Shapes and motion'));
    await tester.pumpAndSettle();
    expect(find.byWidget(rectangles), findsOneWidget);
    await tester.tap(find.byType(AndroidIconButton).first);
    await tester.pumpAndSettle();
    expect(find.byWidget(rectangles), findsNothing);
    final app = tester.widget<WidgetsApp>(find.byType(WidgetsApp));
    expect(
      app.routes?.keys,
      unorderedEquals(['/', for (final e in exampleIndex) '/${e.id}']),
    );
  });

  testWidgets('示例目录按平台分组平铺，点击任意行直接进入示例', (tester) async {
    Components.instance = const .new();
    await tester.pumpWidget(const App(child: ExampleGallery()));
    Future<void> tap(String name) async {
      await tester.tap(label(name));
      await tester.pumpAndSettle();
    }

    expect(find.byType(AndroidBottomTabBar), findsOneWidget);
    expect(find.byType(ListGroup), findsAtLeastNWidgets(2));
    final group = find.ancestor(
      of: label('Shapes and motion'),
      matching: find.byType(ListGroup),
    );
    final rows = find.descendant(of: group, matching: find.byType(ListTile));
    expect(rows.evaluate().length, greaterThan(1));
    expect(
      find.descendant(of: group, matching: find.byType(Divider)),
      findsNWidgets(rows.evaluate().length - 1),
    );
    expect(label('divBasic'), findsOneWidget);
    expect(label('First Material button'), findsNothing);
    await tap('Android');
    expect(label('Material 2 and 3'), findsOneWidget);
    expect(label('First Material button'), findsOneWidget);
    expect(label('Add to cart'), findsOneWidget);
    await tap('Add to cart');
    expect(find.byType(AndroidBottomTabBar), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(AndroidAppBar),
        matching: find.byType(AndroidIconButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(label('First Material button'), findsOneWidget);
    await tap('iOS');
    expect(label('First iOS button'), findsOneWidget);
    expect(label('First Material button'), findsNothing);
    await tap('Windows');
    expect(label('First Windows button'), findsOneWidget);
    await tap('Core');
    expect(label('Shapes and motion'), findsOneWidget);
  });

  testWidgets('示例目录窄屏隐藏 ID，切换平台或清空搜索后恢复滚动位置', (tester) async {
    await tester.binding.setSurfaceSize(const .new(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Components.instance = const .new();
    await tester.pumpWidget(const App(child: ExampleGallery()));
    ScrollState catalog() => tester.state(
      find.ancestor(
        of: find.byType(ListGroup).first,
        matching: find.byType(Scroll),
      ),
    );

    expect(label('Shapes and motion'), findsOneWidget);
    expect(label('divBasic'), findsNothing);
    catalog().jumpTo(180);
    await tester.pumpAndSettle();
    await tester.tap(label('Windows'));
    await tester.pumpAndSettle();
    expect(catalog().offset, 0);
    await tester.tap(label('Core'));
    await tester.pumpAndSettle();
    expect(catalog().offset, 180);
    await tester.tap(find.byType(AndroidInput));
    await tester.pump();
    tester.testTextInput.enterText('DIVtheme');
    await tester.pumpAndSettle();
    expect(label('Day and night'), findsOneWidget);
    expect(label('Shapes and motion'), findsNothing);
    tester.testTextInput.enterText('not-an-example');
    await tester.pumpAndSettle();
    expect(label('No matching examples'), findsOneWidget);
    tester.testTextInput.enterText('');
    await tester.pumpAndSettle();
    expect(catalog().offset, 180);
    expect(label('Shapes and motion'), findsOneWidget);
  });

  testWidgets('从 Material 目录打开 iOS 示例时，按钮不继承目录的描边和底色', (tester) async {
    Components.instance = const .new();
    await tester.pumpWidget(const App(child: ExampleGallery()));
    final gallery = tester.state<NavigatorState>(find.byType(Navigator));
    gallery.pushNamed('/iosStart');
    await tester.pumpAndSettle();
    final filled = tester.renderObject<RenderDiv>(label('Clicks: 0').first);
    expect(filled.committedResolvedStyle.box.bgColor, const Color(0xff007aff));
    expect(filled.committedResolvedStyle.box.border, isNull);

    gallery.pushReplacementNamed('/iosButtons');
    await tester.pumpAndSettle();
    final plain = tester.renderObject<RenderDiv>(label('Switch').first);
    expect(plain.committedResolvedStyle.box.border, isNull);
    expect(plain.committedResolvedStyle.box.bgColor?.a ?? 0, 0);
  });

  testWidgets('Windows 切换外观只更新入口预设，保留输入框与导航器', (tester) async {
    await webPreview(tester, 'winAppearance');
    await tester.pumpAndSettle();
    final field = find.byType(WinInput);
    final editor = tester.state(field);
    final navigator = tester.state(find.byType(Navigator));
    expect(find.byType(App), findsOneWidget);
    await tester.tap(find.byType(Button));
    await tester.pumpAndSettle();
    expect(Components.instance, isA<WinComponents>());
    expect(Div.of(tester.element(field)).getVar<bool>(#win7), isTrue);
    expect(tester.state(field), same(editor));
    expect(tester.state(find.byType(Navigator)), same(navigator));
  });

  testWidgets('品牌入门：三个按钮都能从零开始计数', (tester) async {
    for (final (id, type) in [
      ('m2Start', Button),
      ('winStart', Button),
      ('iosStart', Button),
    ]) {
      await webPreview(tester, id);
      await tester.pumpAndSettle();
      final button = find.byType(type);
      expect(label('Clicks: 0'), findsWidgets);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(label('Clicks: 1'), findsWidgets);
    }
  });

  testWidgets('Android 预设：版本切换保留表单和导航器，确认框看得到新值', (tester) async {
    await webPreview(tester, 'androidVersions');
    await tester.pumpAndSettle();
    final navigator = tester.state(find.byType(Navigator));
    final field = find.byType(AndroidInput);
    final editor = tester.state<InputState>(field);
    editor.selectAll();
    editor.insertText('Piano');
    await tester.pump();
    await tester.tap(find.byType(AndroidSwitch));
    await tester.pumpAndSettle();
    for (final version in [AndroidVersion.m2, AndroidVersion.m3]) {
      await tester.tap(label(version.name.toUpperCase()));
      await tester.pumpAndSettle();
      final preset = Components.instance as AndroidComponents;
      expect(preset.version, version);
      expect(tester.state(field), same(editor));
      expect(editor.text, 'Piano');
      expect(tester.state(find.byType(Navigator)), same(navigator));
      await tester.tap(label('Review'));
      await tester.pumpAndSettle();
      expect(label('25 min · Sound off'), findsOneWidget);
      await tester.tap(label('Done'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('草稿与预览：正文高低变化不移动页签，切回保留输入', (tester) async {
    await webPreview(tester, 'm2Tabs');
    await tester.pumpAndSettle();
    final draft = label('Draft');
    final origin = tester.getCenter(draft);
    final editor = tester.state(find.byType(AndroidInput));
    await tester.tapAt(tester.getCenter(label('Preview')));
    await tester.pumpAndSettle();
    expect(label('See you Saturday!'), findsOneWidget);
    expect(tester.getCenter(draft), origin);
    await tester.tap(draft);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(AndroidInput)), same(editor));
    expect(tester.getCenter(draft), origin);
  });

  testWidgets('品牌表单：空姓名拦截，填写后提交，重置清除回执', (tester) async {
    await webPreview(tester, 'm2Form');
    await tester.pumpAndSettle();
    final buttons = find.descendant(
      of: find.byType(AndroidForm),
      matching: find.byType(Button),
    );
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    expect(label('Not sent'), findsOneWidget);
    await tester.tap(find.byType(AndroidInput).first);
    await tester.pump();
    tester.testTextInput.enterText('Lin');
    await tester.pump();
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    expect(label('Sent: Lin · Seats: 1'), findsOneWidget);
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(label('Not sent'), findsOneWidget);
  });

  testWidgets('品牌弹层：从抽屉返回目标，确认后才更新页面', (tester) async {
    await webPreview(tester, 'm2Overlays');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Button));
    await tester.pumpAndSettle();
    await tester.tap(label('Work').first);
    await tester.pumpAndSettle();
    expect(label('Folder: Inbox'), findsOneWidget);
    await tester.tap(label('Move').first);
    await tester.pumpAndSettle();
    expect(label('Folder: Work'), findsOneWidget);
  });

  testWidgets('品牌桌面：同一便笺只开一次，最小化再激活保留编辑器', (tester) async {
    await webPreview(tester, 'winWindow');
    await tester.pumpAndSettle();
    final tasks = find.byType(WinTaskButton);
    await tester.tap(tasks.first);
    await tester.pumpAndSettle();
    final editor = find.byType(WinTextEditor);
    final state = tester.state(editor);
    await tester.tap(tasks.first);
    await tester.pumpAndSettle();
    expect(tasks, findsNWidgets(2));
    await tester.tap(tasks.last);
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    await tester.tap(tasks.last);
    await tester.pumpAndSettle();
    expect(tester.state(editor), same(state));
  });

  // Library defaults can introduce fallback fonts even when the source is English.
  final han = RegExp(r'\p{Script=Han}', unicode: true);
  for (final group in exampleIndex.map((e) => e.preview.group).toSet()) {
    testWidgets('$group 每个示例都能在窄屏上独立显示', (tester) async {
      final errors = <String, Object>{};
      for (final entry in exampleIndex.where((e) => e.preview.group == group)) {
        await webPreview(tester, entry.id);
        await tester.pumpAndSettle();
        final error = tester.takeException();
        if (error != null) errors[entry.id] = error;
        final labels = tester.allWidgets
            .whereType<Div>()
            .map((div) => div.child)
            .whereType<String>()
            .where(han.hasMatch)
            .toSet();
        if (labels.isNotEmpty) errors['${entry.id} labels'] = labels;
      }
      expect(errors, isEmpty);
    });
  }

  testWidgets('节点示例复用同一只盒子，标签分别显示当前宽度和终点', (tester) async {
    await webPreview(tester, 'divElement');
    final host = find.byType(Div);
    final node = tester.element<DivElement>(host);
    final box = node.renderObject;
    expect(label('144 → 144'), findsOneWidget);
    await tester.tap(host);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 300));
    expect(node.selected, isTrue);
    expect(label('180 → 216'), findsOneWidget);
    expect(box.boxSize.width, 180);
    await tester.pumpAndSettle();
    expect(label('216 → 216'), findsOneWidget);
    expect(tester.element(host), same(node));
    expect(tester.renderObject(host), same(box));
    await tester.tap(host);
    await tester.pumpAndSettle();
    expect(label('144 → 144'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(node.mounted, isFalse);
    expect(DivElement.from(box), isNull);
  });

  testWidgets('独立解析示例同步推送到原 RenderDiv，下一帧 Flutter 读取同一份结果', (tester) async {
    await webPreview(tester, 'divEngines');
    final example = find.byType(EnginesExample);
    expect(
      find.descendant(
        of: example,
        matching: find.byWidgetPredicate((w) => w is Div),
      ),
      findsNothing,
    );
    final host = find.descendant(
      of: example,
      matching: find.byElementPredicate(
        (e) =>
            e is RenderObjectElement &&
            e.widget is! BoxLabel &&
            e.renderObject is RenderDiv,
      ),
    );
    final box = tester.renderObject<RenderDiv>(host);
    expect(DivElement.from(box), isNull);
    void check(Size size, Color color) {
      expect(tester.renderObject(host), same(box));
      expect(box.size, size);
      expect(box.committedResolvedStyle.box.bgColor, color);
      final flutter = find.byWidgetPredicate(
        (w) => w is PhysicalModel && w.color == color,
      );
      expect(tester.getSize(flutter), size);
    }

    check(const .new(64, 10), const .new(0xff5664ad));
    await tester.tap(label('Tap to select'));
    // 不等 Widget 重建或布局，目标快照已经送达。
    expect(box.committedResolvedStyle.box.width?.pxPart, 128);
    await tester.pump();
    check(const .new(128, 14), const .new(0xff087565));
    await tester.tap(label('Tap to reset'));
    expect(box.committedResolvedStyle.box.width?.pxPart, 64);
    await tester.pump();
    check(const .new(64, 10), const .new(0xff5664ad));
  });

  testWidgets('三个矩形并排，只有右边的矩形在按住时变化', (tester) async {
    await preview(tester, divBasic());
    final boxes = find.byType(Div);
    expect(boxes, findsNWidgets(3));
    final left = tester.renderObject<RenderDiv>(boxes.first);
    final middle = tester.renderObject<RenderDiv>(boxes.at(1));
    final render = tester.renderObject<RenderDiv>(boxes.last);
    expect(tester.getCenter(boxes.first).dy, tester.getCenter(boxes.last).dy);
    expect(left.committedResolvedStyle.box.borderRadius, isNull);
    expect(
      middle.committedResolvedStyle.box.borderRadius,
      BorderRadius.circular(16),
    );
    final press = await tester.startGesture(tester.getCenter(boxes.last));
    await tester.pumpAndSettle();
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xFF805AD5));
    expect(
      render.committedResolvedStyle.box.borderRadius,
      BorderRadius.circular(40),
    );
    expect(middle.committedResolvedStyle.box.bgColor, const Color(0xFF409EFF));
    await press.up();
    await tester.pumpAndSettle();
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xFF409EFF));
    expect(
      render.committedResolvedStyle.box.borderRadius,
      BorderRadius.circular(16),
    );
  });

  testWidgets('实体、边框和文本按钮并排，按下变色，松开才计数', (tester) async {
    await webPreview(tester, 'divButton');
    const names = ['Solid', 'Outline', 'Text'];
    final buttons = [for (final name in names) label(name)];
    final renders = [
      for (final button in buttons) tester.renderObject<RenderDiv>(button),
    ];
    final boxes = [
      for (final render in renders) render.committedResolvedStyle.box,
    ];
    expect(boxes[0].bgColor, isNotNull);
    expect(boxes[1].bgColor, isNull);
    expect(boxes[1].border, isNotNull);
    expect(boxes[2].bgColor, isNull);
    expect(boxes[2].border, isNull);

    for (final (i, button) in buttons.indexed) {
      expect(tester.getSize(button).height, 44);
      expect(tester.getCenter(button).dy, tester.getCenter(buttons.first).dy);
      expect(tester.getSize(button), tester.getSize(buttons.first));
      final before = renders[i].committedResolvedStyle;
      final press = await tester.startGesture(tester.getCenter(button));
      await tester.pumpAndSettle();
      final down = renders[i].committedResolvedStyle;
      if (i == 2) {
        expect(down.textStyle.color, isNot(before.textStyle.color));
      } else {
        expect(down.box.bgColor, isNot(before.box.bgColor));
      }
      final result = label('${i + 1}: ${names[i]}');
      expect(result, findsNothing);
      await press.up();
      await tester.pumpAndSettle();
      expect(result, findsOneWidget);
    }
  });

  testWidgets('切换对齐方式时容器大小不变；切换行数时展开长文', (tester) async {
    await webPreview(tester, 'divPosition');
    final box = label('Hello World');
    expect(tester.widget<Div>(box).style?.alignment, Alignment.centerLeft);
    final size = tester.getSize(box);
    await tester.tap(label('Center'));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(box).style?.alignment, Alignment.center);
    await tester.tap(label('Right'));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(box).style?.alignment, Alignment.centerRight);
    expect(tester.getSize(box), size);

    await preview(tester, divOverflow());
    final story = find.byWidgetPredicate(
      (w) => w is Div && w.child.toString().startsWith('Tonight at eight'),
    );
    final single = tester.getSize(story).height;
    await tester.tap(label('Two'));
    await tester.pumpAndSettle();
    final twoLines = tester.getSize(story).height;
    await tester.tap(label('All'));
    await tester.pumpAndSettle();
    expect(twoLines, greaterThan(single));
    expect(tester.getSize(story).height, greaterThan(twoLines));
  });

  testWidgets('切换主题和宽度后显示正确文案，禁用时不增加数量', (tester) async {
    await preview(tester, divTheme());
    await tester.tap(label('Night'));
    await tester.pumpAndSettle();
    expect(label('Good night.'), findsOneWidget);
    await preview(tester, divBreakpoint());
    expect(label('8 stops'), findsOneWidget);
    await tester.tap(label('Wide'));
    await tester.pumpAndSettle();
    expect(label('Lake  to  Library    ·    8 stops'), findsOneWidget);

    await preview(tester, divDisabled());
    await tester.tap(label('Add to bag  ·  0'));
    await tester.pumpAndSettle();
    await tester.tap(label('Off'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(label('Add to bag  ·  1')));
    await tester.pumpAndSettle();
    expect(label('Add to bag  ·  1'), findsOneWidget);
  });

  testWidgets('Div 选中后替换文字，键盘也能激活', (tester) async {
    await preview(tester, divChoice());
    await tester.tap(label('+ Follow'));
    await tester.pumpAndSettle();
    expect(label('Following'), findsOneWidget);
    await tester.sendKeyEvent(.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(.enter);
    await tester.pumpAndSettle();
    expect(label('+ Follow'), findsOneWidget);
  });

  testWidgets('Div 保持原节点，更新动态文本', (tester) async {
    await preview(tester, divLive());
    final node = tester.widget<Div>(
      find.byWidgetPredicate((w) => w is Div && w.child is ValueNotifier<int>),
    );
    final count = node.child as ValueNotifier<int>;
    expect(count.value, 0);
    await tester.tap(label('Check in'));
    await tester.pumpAndSettle();
    expect(count.value, 1);
    expect(find.byWidget(node), findsOneWidget);
  });

  testWidgets('EventEngin 只绑定一次，重建保留引擎，卸载释放宿主', (tester) async {
    await preview(tester, eventHost());
    final box = find.byType(InputBox);
    final render = tester.renderObject<RenderInputBox>(box);
    final initial = render.input.event;
    await tester.tapAt(tester.getTopLeft(box) + const .new(80, 32));
    await tester.pumpAndSettle();
    expect(label('x  80    y  32'), findsOneWidget);
    expect(EventEngin.of(render), same(render.input));
    expect(render.input.event, isNot(same(initial)));
    await tester.pumpWidget(const SizedBox());
    expect(EventEngin.of(render), isNull);
  });

  testWidgets('单击、双击与长按分别计数', (tester) async {
    await preview(tester, eventTap());
    final p = tester.getCenter(label('Try a tap'));
    await tester.tapAt(p);
    await tester.pump(const .new(milliseconds: 350));
    expect(label('Tap 1  /  Two 0  /  Hold 0'), findsOneWidget);
    await tester.tapAt(p);
    await tester.pump(const .new(milliseconds: 100));
    await tester.tapAt(p);
    await tester.pump(const .new(milliseconds: 350));
    expect(label('Tap 1  /  Two 1  /  Hold 0'), findsOneWidget);
    await tester.longPressAt(p);
    await tester.pumpAndSettle();
    expect(label('Tap 1  /  Two 1  /  Hold 1'), findsOneWidget);
  });

  testWidgets('点击按钮获得焦点，回车与空格共用同一个计数', (tester) async {
    await preview(tester, eventKeyboard());
    await tester.tap(label('Click or press Tab'));
    await tester.pumpAndSettle();
    expect(label('Click  ·  1'), findsOneWidget);
    await tester.sendKeyEvent(.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(.space);
    await tester.pumpAndSettle();
    expect(label('Key  ·  3'), findsOneWidget);
  });

  testWidgets('贴纸可以拖动，滚轮只在进度条范围内生效', (tester) async {
    await preview(tester, eventDrag());
    final sticker = label('Drag me');
    final start = tester.getCenter(sticker);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const .new(38, 0));
    await gesture.moveBy(const .new(62, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    // 平移发生在绘制阶段，检查新位置能否点到贴纸，而不是读取原布局坐标。
    final moved = tester.hitTestOnBinding(start + const .new(78, 0));
    expect(
      moved.path.map((e) => e.target),
      contains(tester.renderObject(sticker)),
    );
    await preview(tester, eventWheel());
    final center = tester.getCenter(label('Scroll here  ·  50%'));
    for (final dy in [600.0, -1100.0]) {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: center, scrollDelta: .new(0, dy)),
      );
      await tester.pumpAndSettle();
      expect(
        label(dy > 0 ? 'Scroll here  ·  100%' : 'Scroll here  ·  0%'),
        findsOneWidget,
      );
    }
  });

  testWidgets('双指张开放大标签，复原后仍可用按钮放大', (tester) async {
    await preview(tester, eventScale());
    final center = tester.getCenter(label('100%'));
    final a = await tester.startGesture(
      center - const .new(36, 0),
      pointer: 11,
    );
    final b = await tester.startGesture(
      center + const .new(36, 0),
      pointer: 12,
    );
    await a.moveBy(const .new(-24, 0));
    await b.moveBy(const .new(24, 0));
    await a.moveBy(const .new(-20, 0));
    await b.moveBy(const .new(20, 0));
    await tester.pump();
    expect(label('133%'), findsOneWidget);
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    await tester.tap(label('Reset'));
    await tester.pumpAndSettle();
    expect(label('100%'), findsOneWidget);
    await tester.tap(label('Zoom'));
    await tester.pumpAndSettle();
    expect(label('120%'), findsOneWidget);
  });

  testWidgets('Event 冒泡与阻止冒泡', (tester) async {
    await preview(tester, eventPropagation());
    await tester.tap(label('Bubble'));
    await tester.pumpAndSettle();
    expect(label('Inner 1   /   Outer 1'), findsOneWidget);
    await tester.tap(label('Stop'));
    await tester.pumpAndSettle();
    expect(label('Inner 2   /   Outer 1'), findsOneWidget);
  });

  testWidgets('Event 拖到边界后外层接收剩余位移', (tester) async {
    await preview(tester, eventRelay());
    final gesture = await tester.startGesture(
      tester.getCenter(label('<   Drag sideways   >')),
    );
    await gesture.moveBy(const .new(30, 0));
    await gesture.moveBy(const .new(120, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(label(100), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Div &&
            w.child is int &&
            (w.child as int) > 0 &&
            w.child != 100,
      ),
      findsOneWidget,
    );
  });
}
