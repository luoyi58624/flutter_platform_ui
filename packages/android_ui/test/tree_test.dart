import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TreeState;
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder row(Object key) => find.byKey(ValueKey<Object>(key));
  Finder text(String label) => find.byWidgetPredicate((w) => w is Div && w.child == label);

  testWidgets('横向查看深层文件后滚离，明暗切换不把视口拉回首列', (tester) async {
    TreeItem branch = const TreeItem(value: 'file', label: 'rollout_notes.md');
    for (var i = 9; i >= 0; i--) {
      branch = TreeItem(value: i, label: 'dir$i', children: [branch]);
    }
    final data = TreeController(
      items: [
        branch,
        for (var i = 10; i < 110; i++) TreeItem(value: i, label: 'file$i'),
      ],
    )..expandAll();
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    Widget view(Brightness brightness) => AndroidTestHost.build(
      SizedBox(
        width: 220,
        child: SizedBox(height: 240, child: Tree(controller: data)),
      ),
      brightness: brightness,
    );
    await tester.pumpWidget(view(.light));
    final scroll = data.scrollState!;
    scroll.jumpTo(8 * 48);
    await tester.pumpAndSettle();
    final extent = scroll.dimensionsOf(.horizontal)!.max;
    expect(extent, greaterThan(80));
    await scroll.scrollTo(x: 80, y: scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(row('file'), findsNothing);
    expect(scroll.offset2D.dx, 80);
    await tester.pumpWidget(view(.dark));
    await tester.pumpAndSettle();
    expect(scroll.dimensionsOf(.horizontal)!.max, extent);
    expect(scroll.offset2D.dx, 80);
    data.collapse(0);
    await tester.pumpAndSettle();
    expect(scroll.dimensionsOf(.horizontal)!.max, 0);
    expect(scroll.offset2D.dx, 0);
  });

  testWidgets('48 高/20 缩进/16 字号与箭头尺寸，整行展开只派发一次选择和激活', (tester) async {
    final data = TreeController(
      items: [
        TreeItem(
          value: 'root',
          label: 'Root',
          children: [TreeItem(value: 'leaf', label: 'Leaf')],
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    final events = <String>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: Tree(
            controller: data,
            event: TreeEvent(
              onSelected: (_) => events.add('select'),
              onExpansionChanged: (_, _) => events.add('expand'),
              onNodeTap: (_) => events.add('tap'),
            ),
          ),
        ),
      ),
    );
    final tree = tester.state<TreeState>(find.byType(Tree));
    expect(tree.expandOnTap, true);
    expect((tree.style.rowHeight, tree.style.indent), (48, 20));
    expect(tree.style.rowPadding, EdgeInsetsDirectional.only(start: 8, end: 16));
    expect((tree.style.tree.fontSize, tree.style.tree.iconSize), (16, 24));
    expect((tree.style.expand.width, tree.style.expand.iconSize), (40, 20));
    await tester.tap(row('root'));
    await tester.pumpAndSettle();
    expect(events, ['select', 'expand', 'tap']);
    expect(text('Leaf'), findsOneWidget);
    expect(tester.getTopLeft(text('Leaf')).dx - tester.getTopLeft(text('Root')).dx, 20);
    final vars = Div.of(tester.element(row('root')));
    final resolved = tester.renderObject<RenderDiv>(row('root')).committedResolvedStyle;
    expect(resolved.box.bgColor, vars.primary.withValues(alpha: .08));
    expect(resolved.textStyle.color, vars.primary);
    final arrow = find.descendant(
      of: row('root'),
      matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
    );
    await tester.tap(arrow);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(events, ['select', 'expand', 'tap', 'expand']);
    expect(text('Leaf'), findsNothing);
  });

  testWidgets('暗色选中行在按住期间仍能辨识文字，显式选中配色优先', (tester) async {
    final data = TreeController(items: const [TreeItem(value: 1, label: 'photo_journal.dart')], selectedKey: 1);
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });

    Widget view([Style? override]) => AndroidTestHost.build(
      SizedBox(
        width: 170,
        child: Div(
          style: .new(vars: {Tokens.tree: TreeThemeData(rowStyle: override)}),
          child: Tree(controller: data),
        ),
      ),
      brightness: .dark,
      direction: .rtl,
    );
    await tester.pumpWidget(view());
    final surface = Div.of(tester.element(find.byType(Tree))).currentBgColor;
    Color check() {
      final resolved = tester.renderObject<RenderDiv>(row(1)).committedResolvedStyle;
      final bg = Color.alphaBlend(resolved.box.bgColor!, surface);
      final fg = Color.alphaBlend(resolved.textStyle.color!, bg);
      final a = bg.computeLuminance() + .05;
      final b = fg.computeLuminance() + .05;
      expect(math.max(a, b) / math.min(a, b), greaterThanOrEqualTo(4.5));
      return resolved.box.bgColor!;
    }

    final plain = check();
    final touch = await tester.startGesture(tester.getCenter(row(1)));
    await tester.pump(const Duration(milliseconds: 160));
    expect(check(), isNot(plain));
    await touch.cancel();
    await tester.pumpAndSettle();
    const custom = Color(0xffcfeefa);
    await tester.pumpWidget(view(const Style(onSelected: .new(color: custom))));
    expect(tester.renderObject<RenderDiv>(row(1)).committedResolvedStyle.textStyle.color, custom);
  });

  testWidgets('主题按层合并，明暗禁用行保持 38% 前景、无读屏动作且不误选', (tester) async {
    final data = TreeController(
      items: [TreeItem(value: 'disabled', label: 'Unavailable', disabled: true)],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(
              vars: {Tokens.tree: TreeThemeData(indent: 28, rowStyle: .new(fontWeight: .w600))},
            ),
            child: SizedBox(
              width: 240,
              child: Div(
                style: .new(vars: {Tokens.tree: TreeThemeData(rowStyle: .new(fontSize: 18))}),
                child: Tree(controller: data),
              ),
            ),
          ),
          brightness: dark ? .dark : .light,
        ),
      );
      final skin = tester.state<TreeState>(find.byType(Tree)).style;
      expect((skin.indent, skin.row.fontSize, skin.row.fontWeight), (28, 18, FontWeight.w600));
      final vars = Div.of(tester.element(find.byType(Tree)));
      final disabled = tester.renderObject<RenderDiv>(row('disabled')).committedResolvedStyle;
      expect(disabled.textStyle.color, vars.currentColor.withValues(alpha: .38));
      expect(disabled.box.opacity, 1);
      expect(tester.widget<Div>(row('disabled')).semantics!.properties.label, 'Unavailable');
      expect(tester.widget<Div>(row('disabled')).semantics!.properties.onTap, isNull);
      await tester.tapAt(tester.getCenter(row('disabled')));
      await tester.pumpAndSettle();
      expect(data.selectedKey, isNull);
    }
  });

  testWidgets('分支展开引起行位移和暗色重建不打断可见自定义输入的组字与焦点', (tester) async {
    final focus = FocusNode();
    final data = TreeController(
      items: [
        TreeItem(
          value: 'folder',
          label: 'Folder',
          children: [
            TreeItem(value: 'a', label: 'A'),
            TreeItem(value: 'b', label: 'B'),
          ],
        ),
        TreeItem(value: 'editor', semanticLabel: '编辑节点'),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
      focus.dispose();
    });
    Widget? content(BuildContext context, TreeItem item) =>
        item.value == 'editor' ? Input(value: 'draft', focusNode: focus) : null;
    Widget scene(bool dark) => AndroidTestHost.build(
      SizedBox(
        width: 320,
        child: SizedBox(
          height: 240,
          child: Tree(controller: data, builder: content),
        ),
      ),
      brightness: dark ? .dark : .light,
    );
    await tester.pumpWidget(scene(false));
    focus.requestFocus();
    await tester.pump();
    final editor = tester.state<InputState>(find.byType(Input));
    editor.debugBuffer.applyInput(0, 0, '你', composing: TextRange(start: 0, end: 1));
    data.expand('folder');
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(find.byType(Input)), same(editor));
    await tester.pumpWidget(scene(true));
    expect(tester.state<InputState>(find.byType(Input)), same(editor));
    expect(editor.isComposing, true);
    expect(focus.hasPrimaryFocus, true);
    expect(tester.testTextInput.hasAnyClients, true);
  });

  testWidgets('双倍字号 RTL 窄屏固定 72 行高，长标签省略且五千节点仅挂载可见缓存', (tester) async {
    final focus = FocusNode();
    final data = TreeController(
      items: [for (var i = 0; i < 5000; i++) TreeItem(value: i, label: 'Long node label $i')],
    )..focusNode = focus;
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
      focus.dispose();
    });
    var builds = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 240,
            child: SizedBox(
              height: 216,
              child: Tree(
                controller: data,

                builder: (_, _) {
                  builds++;
                  return null;
                },
              ),
            ),
          ),
        ),
        direction: .rtl,
      ),
    );
    expect(tester.state<TreeState>(find.byType(Tree)).style.rowHeight, 72);
    expect(builds, lessThan(20));
    expect(data.scrollState!.dimensionsOf(.horizontal)!.max, 0);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(data.selectedKey, 4999);
    final label = tester.widget<Div>(text('Long node label 4999'));
    expect(label.style!.textOverflow, TextOverflow.ellipsis, reason: '标签盒本身必须省略，不能只限制行宽');
    expect(row(4999).hitTestable(), findsOneWidget);
    expect(builds, lessThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('品牌图标按阅读方向镜像一次，展开后对准下方；整树高度只跟随可见行', (tester) async {
    final data = TreeController(
      items: const [
        TreeItem(
          value: 'lib',
          label: 'lib',
          leading: Icons.folder,
          children: [TreeItem(value: 'main', label: 'main.dart', leading: Icons.code)],
        ),
        TreeItem(value: 'readme', label: 'README.md'),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      data.dispose();
    });
    final arrow = find.byWidgetPredicate((w) => w is Div && w.child == Icons.chevron_right);
    double angle() {
      final box = tester.renderObject<RenderBox>(arrow);
      return (box.localToGlobal(const Offset(1, 0)) - box.localToGlobal(Offset.zero)).direction;
    }

    for (final direction in TextDirection.values) {
      final rtl = direction == TextDirection.rtl;
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(width: 268, child: Tree(controller: data)),
          direction: direction,
        ),
      );
      final tree = find.byType(Tree);
      expect(tester.widget<Div>(arrow).child, Icons.chevron_right);
      expect(Icons.chevron_right.matchTextDirection, isTrue);
      expect(tester.getSize(arrow), const Size(20, 20));
      expect(angle(), closeTo(0, .001));
      expect(tester.getSize(tree).height, 96);
      double edge(String name) => rtl ? tester.getTopRight(text(name)).dx : tester.getTopLeft(text(name)).dx;
      expect(edge('lib'), closeTo(edge('README.md'), .01));
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      expect(data.selectedKey, isNull);
      expect(tester.getSize(tree).height, 144);
      expect(angle(), closeTo((rtl ? -1 : 1) * (math.pi / 2), .001));
      expect(edge('main.dart') - edge('lib'), closeTo(rtl ? -20 : 20, .01));
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      expect(tester.getSize(tree).height, 96);
      expect(angle(), closeTo(0, .001));
    }
  });

  testWidgets('一个键盘焦点支持 RTL 展开、跳过禁用项和单次激活；使用应用预设的自定义图标', (tester) async {
    final focus = FocusNode();
    final data = TreeController(
      focusNode: focus,
      items: const [
        TreeItem(
          value: 'folder',
          label: 'Folder',
          children: [
            TreeItem(value: 'locked', label: 'Locked', disabled: true),
            TreeItem(value: 'file', label: 'File'),
          ],
        ),
        TreeItem(value: 'last', label: 'Last'),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      data.dispose();
      focus.dispose();
    });
    final calls = <String>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 260,
          child: Tree(
            controller: data,
            event: TreeEvent(
              onSelected: (node) => calls.add('select ${node.value}'),
              onExpansionChanged: (node, open) => calls.add('expand $open'),
              onNodeTap: (node) => calls.add('tap ${node.value}'),
            ),
          ),
        ),
        components: const TestIconPreset(_TreeIcons()),
        direction: .rtl,
      ),
    );
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Icons.navigate_next), findsOneWidget);
    await tester.tap(row('folder'));
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(focus.traversalDescendants, isEmpty);
    expect(calls, ['select folder', 'expand true', 'tap folder']);
    calls.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(data.selectedKey, 'file');
    expect(tester.widget<Div>(row('file')).semantics!.properties.selected, isTrue);
    expect(tester.widget<Div>(row('folder')).semantics!.properties.expanded, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(calls, ['select file', 'tap file', 'select folder', 'expand false']);
    expect(row('file'), findsNothing);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.takeException(), isNull);
  });
}

class _TreeIcons extends AndroidPlatformIcons {
  const _TreeIcons();

  @override
  IconData get treeExpand => Icons.navigate_next;
}
