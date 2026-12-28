import 'package:core_widgets/cores.dart'
    show Div, DivElement, EventEngin, RenderDiv;
import 'package:docs/examples/div/basic.dart' show rectangles;
import 'package:docs/examples/div/engines.dart' show EnginesExample;
import 'package:docs/examples/host.dart';
import 'package:docs/gallery.dart';
import 'package:docs/preview.dart';
import 'package:docs/preview.g.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart'
    show M2Button, M2Form, M2IconButton, M2Input;
import 'package:win_ui/win_ui.dart'
    show WinButton, WinTaskButton, WinTextEditor;

void main() {
  Finder label(Object value) => find.byWidgetPredicate(
    (w) => (w is Div && w.child == value) || (w is BoxLabel && w.text == value),
  );

  Future<void> preview(WidgetTester tester, Widget child) =>
      tester.pumpWidget(Directionality(textDirection: .ltr, child: child));

  // 按 el_docs 的实际内边距限制预览，避免浏览器里出现底部溢出。
  Future<void> webPreview(WidgetTester tester, String id) {
    final entry = exampleIndex.singleWhere((e) => e.id == id);
    return preview(
      tester,
      Center(
        child: SizedBox(
          width: 280,
          height: entry.preview.size!.height,
          child: Padding(padding: const .all(24), child: entry.build()),
        ),
      ),
    );
  }

  testWidgets('独立目录按需进入示例，返回后释放上一个节点', (tester) async {
    await tester.pumpWidget(const ExampleGallery());
    expect(find.byWidget(rectangles), findsNothing);
    expect(find.byType(InputBox), findsNothing);
    await tester.tap(label('矩形、圆角与动画'));
    await tester.pumpAndSettle();
    expect(find.byWidget(rectangles), findsOneWidget);
    await tester.tap(find.byType(M2IconButton).first);
    await tester.pumpAndSettle();
    expect(find.byWidget(rectangles), findsNothing);
    final app = tester.widget<WidgetsApp>(find.byType(WidgetsApp));
    expect(
      app.routes?.keys,
      unorderedEquals(['/', for (final e in exampleIndex) '/${e.id}']),
    );
  });

  testWidgets('品牌入门：两个按钮都能从零开始计数', (tester) async {
    for (final id in ['m2Start', 'winStart']) {
      await webPreview(tester, id);
      await tester.pumpAndSettle();
      final button = find.byType(id == 'm2Start' ? M2Button : WinButton);
      expect(label('已点击 0 次'), findsWidgets);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(label('已点击 1 次'), findsWidgets);
    }
  });

  testWidgets('草稿与预览：正文高低变化不移动页签，切回保留输入', (tester) async {
    await webPreview(tester, 'm2Tabs');
    await tester.pumpAndSettle();
    final draft = label('草稿');
    final origin = tester.getCenter(draft);
    final editor = tester.state(find.byType(M2Input));
    await tester.tap(label('预览'));
    await tester.pumpAndSettle();
    expect(label('周六见！'), findsOneWidget);
    expect(tester.getCenter(draft), origin);
    await tester.tap(draft);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(M2Input)), same(editor));
    expect(tester.getCenter(draft), origin);
  });

  testWidgets('品牌表单：空姓名拦截，填写后提交，重置清除回执', (tester) async {
    await webPreview(tester, 'm2Form');
    await tester.pumpAndSettle();
    final buttons = find.descendant(
      of: find.byType(M2Form),
      matching: find.byType(M2Button),
    );
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    expect(label('尚未提交'), findsOneWidget);
    await tester.tap(find.byType(M2Input).first);
    await tester.pump();
    tester.testTextInput.enterText('小林');
    await tester.pump();
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    expect(label('上次报名：小林 · 1 位'), findsOneWidget);
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(label('尚未提交'), findsOneWidget);
  });

  testWidgets('品牌弹层：从抽屉返回目标，确认后才更新页面', (tester) async {
    await webPreview(tester, 'm2Overlays');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(M2Button));
    await tester.pumpAndSettle();
    await tester.tap(label('工作').first);
    await tester.pumpAndSettle();
    expect(label('当前位置：收件箱'), findsOneWidget);
    await tester.tap(label('移动').first);
    await tester.pumpAndSettle();
    expect(label('当前位置：工作'), findsOneWidget);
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

  for (final group in exampleIndex.map((e) => e.preview.group).toSet()) {
    testWidgets('$group 每个示例都能在窄屏上独立显示', (tester) async {
      for (final entry in exampleIndex.where((e) => e.preview.group == group)) {
        await webPreview(tester, entry.id);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: entry.id);
      }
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
    await tester.tap(label('点击选中'));
    // 不等 Widget 重建或布局，目标快照已经送达。
    expect(box.committedResolvedStyle.box.width?.pxPart, 128);
    await tester.pump();
    check(const .new(128, 14), const .new(0xff087565));
    await tester.tap(label('已选中，点击恢复'));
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
    const names = ['实体按钮', '边框按钮', '文本按钮'];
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
      final result = label('第 ${i + 1} 次点击：${names[i]}');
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
    await tester.tap(label('居中'));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(box).style?.alignment, Alignment.center);
    await tester.tap(label('靠右'));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(box).style?.alignment, Alignment.centerRight);
    expect(tester.getSize(box), size);

    await preview(tester, divOverflow());
    final story = find.byWidgetPredicate(
      (w) => w is Div && w.child.toString().startsWith('今晚八点'),
    );
    final single = tester.getSize(story).height;
    await tester.tap(label('两行'));
    await tester.pumpAndSettle();
    final twoLines = tester.getSize(story).height;
    await tester.tap(label('全文'));
    await tester.pumpAndSettle();
    expect(twoLines, greaterThan(single));
    expect(tester.getSize(story).height, greaterThan(twoLines));
  });

  testWidgets('切换主题和宽度后显示正确文案，禁用时不增加数量', (tester) async {
    await preview(tester, divTheme());
    await tester.tap(label('夜晚'));
    await tester.pumpAndSettle();
    expect(label('晚安，明天见。'), findsOneWidget);
    await preview(tester, divBreakpoint());
    expect(label('共 8 站'), findsOneWidget);
    await tester.tap(label('宽卡片'));
    await tester.pumpAndSettle();
    expect(label('东湖路  →  市图书馆    ·    共 8 站'), findsOneWidget);

    await preview(tester, divDisabled());
    await tester.tap(label('加入购物袋  ·  0'));
    await tester.pumpAndSettle();
    await tester.tap(label('禁用'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(label('加入购物袋  ·  1')));
    await tester.pumpAndSettle();
    expect(label('加入购物袋  ·  1'), findsOneWidget);
  });

  testWidgets('Div 选中后替换文字，键盘也能激活', (tester) async {
    await preview(tester, divChoice());
    await tester.tap(label('＋  关注更新'));
    await tester.pumpAndSettle();
    expect(label('✓  已关注'), findsOneWidget);
    await tester.sendKeyEvent(.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(.enter);
    await tester.pumpAndSettle();
    expect(label('＋  关注更新'), findsOneWidget);
  });

  testWidgets('Div 保持原节点，更新动态文本', (tester) async {
    await preview(tester, divLive());
    final node = tester.widget<Div>(
      find.byWidgetPredicate((w) => w is Div && w.child is ValueNotifier<int>),
    );
    final count = node.child as ValueNotifier<int>;
    expect(count.value, 0);
    await tester.tap(label('点击签到'));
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
    final p = tester.getCenter(label('点一下，试试看'));
    await tester.tapAt(p);
    await tester.pump(const .new(milliseconds: 350));
    expect(label('单击 1 次   ·   双击 0 次   ·   长按 0 次'), findsOneWidget);
    await tester.tapAt(p);
    await tester.pump(const .new(milliseconds: 100));
    await tester.tapAt(p);
    await tester.pump(const .new(milliseconds: 350));
    expect(label('单击 1 次   ·   双击 1 次   ·   长按 0 次'), findsOneWidget);
    await tester.longPressAt(p);
    await tester.pumpAndSettle();
    expect(label('单击 1 次   ·   双击 1 次   ·   长按 1 次'), findsOneWidget);
  });

  testWidgets('点击按钮获得焦点，回车与空格共用同一个计数', (tester) async {
    await preview(tester, eventKeyboard());
    await tester.tap(label('点我，或用 Tab 选中我'));
    await tester.pumpAndSettle();
    expect(label('点击  ·  累计 1 次'), findsOneWidget);
    await tester.sendKeyEvent(.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(.space);
    await tester.pumpAndSettle();
    expect(label('键盘  ·  累计 3 次'), findsOneWidget);
  });

  testWidgets('贴纸可以拖动，滚轮只在进度条范围内生效', (tester) async {
    await preview(tester, eventDrag());
    final sticker = label('拖动我');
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
    final center = tester.getCenter(label('在这里滚动  ·  50%'));
    for (final dy in [600.0, -1100.0]) {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: center, scrollDelta: .new(0, dy)),
      );
      await tester.pumpAndSettle();
      expect(label(dy > 0 ? '在这里滚动  ·  100%' : '在这里滚动  ·  0%'), findsOneWidget);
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
    await tester.tap(label('复原'));
    await tester.pumpAndSettle();
    expect(label('100%'), findsOneWidget);
    await tester.tap(label('放大'));
    await tester.pumpAndSettle();
    expect(label('120%'), findsOneWidget);
  });

  testWidgets('Event 冒泡与阻止冒泡', (tester) async {
    await preview(tester, eventPropagation());
    await tester.tap(label('允许冒泡'));
    await tester.pumpAndSettle();
    expect(label('内层 1 次   /   外层 1 次'), findsOneWidget);
    await tester.tap(label('只改内层'));
    await tester.pumpAndSettle();
    expect(label('内层 2 次   /   外层 1 次'), findsOneWidget);
  });

  testWidgets('Event 拖到边界后外层接收剩余位移', (tester) async {
    await preview(tester, eventRelay());
    final gesture = await tester.startGesture(
      tester.getCenter(label('←   在这里水平拖动   →')),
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
