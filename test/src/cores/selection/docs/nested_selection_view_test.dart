import 'package:base_ui/base_ui.dart'
    show
        ElEvent,
        ElScroll,
        ElSelectionController,
        ElSelectionBehavior,
        ElDocsSelection,
        ElSliverList,
        ElStyle,
        ElUserSelect,
        ElView;

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/src/cores/div/render/view.dart' show ElRenderView;

import 'package:base_ui/src/cores/selection/core/core.dart' show SelectionIsland, selectionParticipantOf;
import 'package:base_ui/src/cores/selection/docs/index.dart' show RenderSelectionView;

import '../support/overlay.dart';
import '../support/selection.dart';
import '../support/el_test_app.dart';

/// 文档根嵌套语义锁：
///
/// - 同一浮层内，内层根并入最外层文档，选择手势全部由外层处理（可以从内层拖出、从外层拖入）
/// - 内层根保留焦点与快捷键：按下内层即持焦，Ctrl+A 只选中内层子树，Esc/Ctrl+C 作用于整个选区
/// - 内层控制器只看自己的子树：text 是落在子树内的部分，selectAll 只选子树，clear 清除整个选区
/// - 外层禁用、启用的选区岛、不同浮层都会让内层回到独立文档

Widget _app(Widget child) {
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  );
}

const _outerTopKey = Key('outer-top-text');
const _innerKey = Key('inner-text');
const _outerBottomKey = Key('outer-bottom-text');
const _deepKey = Key('deep-text');

/// 外层（全局）+ 内层（组件自带）双包裹结构。
Widget _nested({
  required ElSelectionController outer,
  required ElSelectionController inner,
  bool outerEnabled = true,
  bool innerEnabled = true,
  ValueChanged<String?>? onInnerSelectionChanged,
  Widget Function(Widget inner)? wrapInner,
}) {
  final innerRoot = ElDocsSelection(
    controller: inner,
    enabled: innerEnabled,
    onSelectionChanged: onInnerSelectionChanged,
    child: const ElView(child: 'bravo two', key: _innerKey),
  );
  return ElDocsSelection(
    enabled: outerEnabled,
    controller: outer,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ElView(child: 'alpha one', key: _outerTopKey),
        wrapInner?.call(innerRoot) ?? innerRoot,
        const ElView(child: 'charlie three', key: _outerBottomKey),
      ],
    ),
  );
}

List<RenderSelectionView> _roots(WidgetTester tester) {
  // allRenderObjects 按 element 遍历：选区根上方的组件元素（Focus 包装等）
  // 会把同一个 render 报多次，按 identity 去重（Set 保插入序）。
  return tester.allRenderObjects.whereType<RenderSelectionView>().toSet().toList();
}

/// 按 key 取文本参与者的当前选区 range。
TextRange? _rangeOf(WidgetTester tester, Key key) {
  final render = tester.renderObject<ElRenderView>(find.byKey(key));
  return selectionParticipantOf(render)?.currentSelectionRange;
}

FocusNode? get _primaryFocus => FocusManager.instance.primaryFocus;

Future<void> _mouseDrag(WidgetTester tester, Offset from, Offset to) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.down(from);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(to);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.removePointer();
  await tester.pumpAndSettle();
}

Future<void> _mouseTap(WidgetTester tester, Offset position) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.down(position);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.removePointer();
  // 越过双击窗口，下一次按下不会被算成连击。
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _pressCommand(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

Offset _start(WidgetTester tester, Key key) => tester.getRect(find.byKey(key)).centerLeft + const Offset(1, 0);
Offset _end(WidgetTester tester, Key key) => tester.getRect(find.byKey(key)).centerRight - const Offset(1, 0);

void main() {
  testWidgets('嵌套根并入外层文档：外层全选包含内层，内层控制器只看自己的子树', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner)));
    final roots = _roots(tester);
    expect(roots, hasLength(2));
    expect(roots.first.isNested, isFalse);
    expect(roots.last.isNested, isTrue);

    outer.selectAll();
    await tester.pump();
    expect(outer.text, 'alpha one\nbravo two\ncharlie three');
    expect(inner.text, 'bravo two');
    expect(_rangeOf(tester, _innerKey), const TextRange(start: 0, end: 9));

    inner.selectAll();
    await tester.pump();
    expect(inner.text, 'bravo two');
    expect(outer.text, 'bravo two', reason: '内层全选只选中自己的子树，外层随之只剩这一段');
    expect(_rangeOf(tester, _outerTopKey), isNull);
    expect(_rangeOf(tester, _outerBottomKey), isNull);

    outer.selectAll();
    await tester.pump();
    inner.clear();
    await tester.pump();
    expect(outer.hasSelection, isFalse, reason: '内层清除作用于整个共享选区');
    expect(inner.hasSelection, isFalse);
  });

  testWidgets('外层拖选跨过内层时连续选中内层内容', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner)));
    await _mouseDrag(tester, _start(tester, _outerTopKey), _end(tester, _outerBottomKey));
    expect(outer.text, 'alpha one\nbravo two\ncharlie three');
    expect(inner.text, 'bravo two');
    expect(_rangeOf(tester, _innerKey), const TextRange(start: 0, end: 9));
  });

  testWidgets('内层起手拖动由外层处理，可以拖出内层', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner)));
    await _mouseDrag(tester, _start(tester, _innerKey), _end(tester, _outerBottomKey));
    expect(outer.text, 'bravo two\ncharlie three');
    expect(inner.text, 'bravo two');
    expect(_rangeOf(tester, _outerBottomKey), const TextRange(start: 0, end: 13));

    // 反向拖出到外层上方同样连续。
    await _mouseDrag(tester, _end(tester, _innerKey), _start(tester, _outerTopKey));
    expect(outer.text, 'alpha one\nbravo two');
    expect(inner.text, 'bravo two');
  });

  testWidgets('部分选中时内层控制器只给出子树内的片段', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner)));
    await _mouseDrag(tester, tester.getCenter(find.byKey(_outerTopKey)), tester.getCenter(find.byKey(_innerKey)));
    final part = inner.text!;
    expect(part, isNotEmpty);
    expect(part.length, lessThan('bravo two'.length));
    expect('bravo two'.startsWith(part), isTrue);
    expect(outer.text, endsWith('\n$part'));
    expect('alpha one'.endsWith(outer.text!.split('\n').first), isTrue);
  });

  testWidgets('按下内层后内层根持焦，Ctrl+A 只选中内层；按下外层后焦点回到外层', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner)));
    final [outerRoot, innerRoot] = _roots(tester);

    await _mouseTap(tester, tester.getCenter(find.byKey(_innerKey)));
    expect(_primaryFocus, same(innerRoot.rootFocusNode));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(outer.text, 'bravo two', reason: '内层全选是选中自身，不是外层整个文档');
    expect(inner.text, 'bravo two');
    expect(_rangeOf(tester, _outerTopKey), isNull);

    await _mouseTap(tester, tester.getCenter(find.byKey(_outerTopKey)));
    expect(_primaryFocus, same(outerRoot.rootFocusNode));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(outer.text, 'alpha one\nbravo two\ncharlie three');
  });

  testWidgets('内层持焦时 Ctrl+C 复制整个选区，Esc 清除整个选区', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner)));
    final innerRoot = _roots(tester).last;

    await _mouseDrag(tester, _start(tester, _innerKey), _end(tester, _outerBottomKey));
    expect(_primaryFocus, same(innerRoot.rootFocusNode), reason: '从内层按下的拖选由外层处理，焦点留在内层');
    await _pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard, 'bravo two\ncharlie three');

    await inner.copy();
    expect(clipboard, 'bravo two', reason: '内层控制器复制落在子树内的部分');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(outer.hasSelection, isFalse);
    expect(inner.hasSelection, isFalse);
  });

  testWidgets('外层禁用时内层成为独立文档，恢复后重新并入外层', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    final changes = <String?>[];
    var notifications = 0;
    inner.addListener(() => notifications++);
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    var enabled = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return _nested(outer: outer, inner: inner, outerEnabled: enabled, onInnerSelectionChanged: changes.add);
          },
        ),
      ),
    );

    outer.selectAll();
    await tester.pump();
    expect(changes, ['bravo two']);
    expect(notifications, 1);

    rebuild(() => enabled = false);
    await tester.pump();
    expect(changes, ['bravo two', null]);
    expect(notifications, 2);
    final innerRoot = _roots(tester).last;
    expect(innerRoot.isNested, isFalse);
    expect(innerRoot.selectionEnabled, isTrue);
    outer.selectAll();
    await tester.pump();
    expect(outer.text, isNull);

    await _mouseDrag(tester, _start(tester, _innerKey), _end(tester, _outerBottomKey));
    expect(changes.last, 'bravo two');
    expect(inner.text, 'bravo two', reason: '独立后由内层自己处理拖选，只覆盖自己的内容');
    expect(_rangeOf(tester, _outerBottomKey), isNull);

    final beforeMerge = changes.length;
    final notificationsBeforeMerge = notifications;
    rebuild(() => enabled = true);
    await tester.pump();
    expect(changes.skip(beforeMerge), [null]);
    expect(notifications, notificationsBeforeMerge + 1);
    expect(innerRoot.isNested, isTrue);
    expect(inner.hasSelection, isFalse, reason: '内容搬回外层文档时撤下独立期间的选区');
    outer.selectAll();
    await tester.pump();
    expect(outer.text, 'alpha one\nbravo two\ncharlie three');
    expect(inner.text, 'bravo two');
  });

  testWidgets('内层禁用时内容不参与任何文档', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner, innerEnabled: false)));
    outer.selectAll();
    inner.selectAll();
    await tester.pump();
    expect(outer.text, 'alpha one\ncharlie three');
    expect(inner.text, isNull);
  });

  testWidgets('启用的选区岛内的文档根保持独立，关闭选区岛后并入外层', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    var island = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return _nested(
              outer: outer,
              inner: inner,
              wrapInner: (child) => SelectionIsland(enabled: island, child: child),
            );
          },
        ),
      ),
    );
    final innerRoot = _roots(tester).last;
    expect(innerRoot.isNested, isFalse);

    await _mouseDrag(tester, _start(tester, _innerKey), _end(tester, _innerKey));
    expect(inner.text, 'bravo two', reason: '岛内的根自己处理拖选');
    expect(outer.hasSelection, isFalse);
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(inner.text, 'bravo two');
    expect(outer.text, isNull);

    rebuild(() => island = false);
    await tester.pump();
    expect(innerRoot.isNested, isTrue);
    outer.selectAll();
    await tester.pump();
    expect(outer.text, 'alpha one\nbravo two\ncharlie three');
  });

  testWidgets('不同浮层里的文档根不并入下面的文档', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(
      _app(
        _nested(
          outer: outer,
          inner: inner,
          wrapInner: (child) => SizedBox(width: 200, height: 30, child: ElTestOverlay(child: child)),
        ),
      ),
    );
    expect(_roots(tester).last.isNested, isFalse);
    outer.selectAll();
    await tester.pump();
    expect(outer.text, 'alpha one\ncharlie three');
    expect(inner.text, isNull);

    await _mouseDrag(tester, _start(tester, _innerKey), _end(tester, _outerBottomKey));
    expect(inner.text, 'bravo two');
  });

  testWidgets('三层嵌套都并入最外层文档，各层控制器与 Ctrl+A 只覆盖各自的子树', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    final deep = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    addTearDown(deep.dispose);
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: outer,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ElView(child: 'alpha one', key: _outerTopKey),
              ElDocsSelection(
                controller: inner,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ElView(child: 'bravo two', key: _innerKey),
                    ElDocsSelection(
                      controller: deep,
                      child: const ElView(child: 'delta four', key: _deepKey),
                    ),
                  ],
                ),
              ),
              const ElView(child: 'charlie three', key: _outerBottomKey),
            ],
          ),
        ),
      ),
    );
    final [outerRoot, innerRoot, deepRoot] = _roots(tester);
    expect(innerRoot.isNested && deepRoot.isNested, isTrue);

    outer.selectAll();
    await tester.pump();
    expect(outer.text, 'alpha one\nbravo two\ndelta four\ncharlie three');
    expect(inner.text, 'bravo two\ndelta four');
    expect(deep.text, 'delta four');

    await _mouseTap(tester, tester.getCenter(find.byKey(_deepKey)));
    expect(_primaryFocus, same(deepRoot.rootFocusNode));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(outer.text, 'delta four');

    await _mouseTap(tester, tester.getCenter(find.byKey(_innerKey)));
    expect(_primaryFocus, same(innerRoot.rootFocusNode));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(outer.text, 'bravo two\ndelta four');
    expect(deep.text, 'delta four');

    await _mouseDrag(tester, _start(tester, _deepKey), _end(tester, _outerBottomKey));
    expect(outer.text, 'delta four\ncharlie three', reason: '最深层起手的拖选同样由最外层处理');
    expect(outerRoot.isNested, isFalse);
  });

  testWidgets('嵌套根卸载后外层文档照常工作，不残留焦点范围', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    var showInner = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return _nested(outer: outer, inner: inner, wrapInner: (child) => showInner ? child : const SizedBox());
          },
        ),
      ),
    );
    await _mouseTap(tester, tester.getCenter(find.byKey(_innerKey)));
    rebuild(() => showInner = false);
    await tester.pump();
    expect(_roots(tester), hasLength(1));
    await _mouseTap(tester, tester.getCenter(find.byKey(_outerTopKey)));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(outer.text, 'alpha one\ncharlie three');
  });

  // ---- 第十一节 E 组：嵌套作用域补充合同 ----

  testWidgets('右键菜单的全选跟随按下位置所属的作用域：在内层右键全选只选内层', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final probe = SelectionProbeControls();
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(withSelectionProbe(probe, _nested(outer: outer, inner: inner))));

    outer.selectAll();
    await tester.pump();
    await mouseSecondaryClick(tester, tester.getCenter(find.byKey(_innerKey)));
    expect(probe.toolbarItems, isNotNull, reason: '在已选内容上右键打开菜单');
    expect(probe.invoke(ContextMenuButtonType.selectAll), isTrue);
    await tester.pump();
    expect(outer.text, 'bravo two', reason: '在内层按下的菜单全选只选内层子树');
    expect(inner.text, 'bravo two');
    expect(_rangeOf(tester, _outerTopKey), isNull);
    expect(_rangeOf(tester, _outerBottomKey), isNull);

    // 对照：在外层内容上右键全选，选中整个文档。
    outer.selectAll();
    await tester.pump();
    probe.toolbarItems = null;
    await mouseSecondaryClick(tester, tester.getCenter(find.byKey(_outerTopKey)));
    expect(probe.invoke(ContextMenuButtonType.selectAll), isTrue);
    await tester.pump();
    expect(outer.text, 'alpha one\nbravo two\ncharlie three');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('内层 onSelectionChanged 只在内层子树内的选中文本变化时触发', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    final outerChanges = <String?>[];
    final innerChanges = <String?>[];
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: outer,
          onSelectionChanged: outerChanges.add,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ElView(child: 'alpha one', key: _outerTopKey),
              ElDocsSelection(
                controller: inner,
                onSelectionChanged: innerChanges.add,
                child: const ElView(child: 'bravo two', key: _innerKey),
              ),
              const ElView(child: 'charlie three', key: _outerBottomKey),
            ],
          ),
        ),
      ),
    );

    await _mouseDrag(tester, _start(tester, _outerTopKey), tester.getCenter(find.byKey(_outerBottomKey)));
    expect(inner.text, 'bravo two');
    expect(innerChanges.last, 'bravo two');
    expect(outerChanges.last, outer.text);
    final innerCount = innerChanges.length;
    final outerCount = outerChanges.length;

    // 只改动外层中内层之外的部分：外层回调触发，内层不触发。
    await mouseClick(tester, _end(tester, _outerBottomKey), shift: true);
    expect(outer.text, 'alpha one\nbravo two\ncharlie three');
    expect(outerChanges.length, greaterThan(outerCount));
    expect(outerChanges.last, 'alpha one\nbravo two\ncharlie three');
    expect(innerChanges.length, innerCount, reason: '内层子树内的选中文本没有变化');

    // 焦点端缩回内层中部：内层文本变化，内层回调触发。
    await mouseClick(tester, tester.getCenter(find.byKey(_innerKey)), shift: true);
    expect(innerChanges.length, greaterThan(innerCount));
    expect(innerChanges.last, inner.text);
    expect(inner.text, isNot('bravo two'));
    for (var i = 1; i < innerChanges.length; i++) {
      expect(innerChanges[i], isNot(innerChanges[i - 1]), reason: '相同文本不重复通知（第 $i 次）');
    }
  });

  testWidgets('在内层按下、拖到外层后松开，再按 Ctrl+A 选中内层子树', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_app(_nested(outer: outer, inner: inner)));
    final innerRoot = _roots(tester).last;

    await _mouseDrag(tester, _start(tester, _innerKey), _end(tester, _outerBottomKey));
    expect(outer.text, 'bravo two\ncharlie three');
    expect(_primaryFocus, same(innerRoot.rootFocusNode));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(outer.text, 'bravo two', reason: '焦点仍在内层，Ctrl+A 按内层作用域替换原选区');
    expect(inner.text, 'bravo two');
    expect(_rangeOf(tester, _outerBottomKey), isNull);
  });

  testWidgets('拖选进行中把外层设为禁用：手势撤销，内层独立，无残留高亮', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    var enabled = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return _nested(outer: outer, inner: inner, outerEnabled: enabled);
          },
        ),
      ),
    );
    final innerRoot = _roots(tester).last;

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(_start(tester, _outerTopKey));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveTo(tester.getCenter(find.byKey(_innerKey)));
    await tester.pump(const Duration(milliseconds: 16));
    expect(outer.hasSelection, isTrue);
    expect(inner.hasSelection, isTrue);

    rebuild(() => enabled = false);
    await tester.pump();
    expect(innerRoot.isNested, isFalse);
    expect(outer.hasSelection, isFalse);
    expect(inner.hasSelection, isFalse);
    for (final key in [_outerTopKey, _innerKey, _outerBottomKey]) {
      expect(_rangeOf(tester, key), isNull, reason: '$key 不应残留高亮');
    }

    // 撤销后的同一指针继续移动、松开，不再驱动任何文档。
    await gesture.moveTo(_end(tester, _outerBottomKey));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveTo(_end(tester, _innerKey));
    await tester.pump(const Duration(milliseconds: 16));
    expect(inner.hasSelection, isFalse);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pump(const Duration(milliseconds: 500));
    expect(outer.hasSelection, isFalse);
    expect(inner.hasSelection, isFalse);

    // 独立后的内层自己处理新的拖选。
    await _mouseDrag(tester, _start(tester, _innerKey), _end(tester, _innerKey));
    expect(inner.text, 'bravo two');
  });

  for (final (outerBelt, innerBelt, scrolls) in [(0.0, 100.0, false), (100.0, 0.0, true)]) {
    testWidgets('内层设置的自动滚动感应带与外层不同：并入后按外层配置（外层 $outerBelt，内层 $innerBelt）', (tester) async {
      final outer = ElSelectionController();
      final inner = ElSelectionController();
      final scroll = ScrollController();
      addTearDown(outer.dispose);
      addTearDown(inner.dispose);
      addTearDown(scroll.dispose);
      const style = ElStyle(fontSize: 20, lineHeight: 1);
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 400,
            height: 200,
            child: withSelectionInteraction(
              ElSelectionBehavior(verticalAutoScrollBeltExtent: outerBelt),
              ElDocsSelection(
                controller: outer,
                child: ElScroll(
                  controller: scroll,
                  children: [
                    const ElView(key: _outerTopKey, style: style, child: 'alpha one'),
                    withSelectionInteraction(
                      ElSelectionBehavior(verticalAutoScrollBeltExtent: innerBelt),
                      ElDocsSelection(
                        controller: inner,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < 4; i++)
                              ElView(key: ValueKey('inner-$i'), style: style, child: 'inner-$i'),
                          ],
                        ),
                      ),
                    ),
                    for (var i = 0; i < 40; i++) ElView(style: style, child: 'tail-$i'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(_roots(tester).last.isNested, isTrue);

      // 从内层起手，停在距视口底边 40px 处：只有 100px 感应带会起滚，鼠标默认 20px 与 0 都不会。
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.down(_start(tester, const ValueKey('inner-0')));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveTo(const Offset(100, 160));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(outer.hasSelection, isTrue);
      expect(scroll.offset > 0, scrolls, reason: '感应带取外层的 $outerBelt，而不是内层的 $innerBelt');
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.removePointer();
      await tester.pump(const Duration(milliseconds: 500));
    });
  }

  testWidgets('内层含 builder 列表：Ctrl+A 按内层视口收集新可见条目', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    final scroll = ScrollController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    addTearDown(scroll.dispose);
    const style = ElStyle(fontSize: 20, lineHeight: 1);
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: outer,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ElView(key: _outerTopKey, style: style, child: 'alpha one'),
              SizedBox(
                width: 300,
                height: 100,
                child: ElDocsSelection(
                  controller: inner,
                  child: ElScroll.sliver(
                    controller: scroll,
                    slivers: [
                      ElSliverList.builder(
                        itemCount: 50,
                        itemBuilder: (_, i) => ElView(key: ValueKey('item-$i'), style: style, child: 'item-$i'),
                      ),
                    ],
                  ),
                ),
              ),
              const ElView(key: _outerBottomKey, style: style, child: 'charlie three'),
            ],
          ),
        ),
      ),
    );
    final cached = find.byKey(const ValueKey('item-7'), skipOffstage: false);
    expect(cached, findsOneWidget, reason: '缓存区内的条目已挂载但不可见');
    final innerRoot = _roots(tester).last;

    await _mouseTap(tester, tester.getCenter(find.byKey(const ValueKey('item-1'))));
    expect(_primaryFocus, same(innerRoot.rootFocusNode));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    const visible = 'item-0\nitem-1\nitem-2\nitem-3\nitem-4';
    expect(outer.text, visible);
    expect(inner.text, visible);
    expect(participantRange(tester, cached), isNull, reason: '缓存区条目不选');
    expect(_rangeOf(tester, _outerTopKey), isNull);

    scroll.jumpTo(400);
    await tester.pumpAndSettle();
    const accumulated = '$visible\nitem-20\nitem-21\nitem-22\nitem-23\nitem-24';
    expect(inner.text, accumulated);
    expect(outer.text, accumulated);
    expect(_rangeOf(tester, _outerBottomKey), isNull);
    expect(find.byKey(const ValueKey('item-0'), skipOffstage: false), findsNothing);

    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(_rangeOf(tester, const ValueKey('item-0')), const TextRange(start: 0, end: 6));
    expect(inner.text, accumulated);

    // 对照：外层持焦全选，普通内容整段选中，列表仍只取可见条目。
    await _mouseTap(tester, tester.getCenter(find.byKey(_outerTopKey)));
    await _pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(outer.text, 'alpha one\n$visible\ncharlie three');
  });

  testWidgets('文档页 + 代码预览完整流程：拖入代码、代码内全选、正文全选、从代码拖出、复制按钮与目录', (tester) async {
    const intro = Key('intro');
    const next = Key('next');
    const toc1 = Key('toc-1');
    const toc2 = Key('toc-2');
    const copyButton = Key('copy-button');
    const body = ElStyle(fontSize: 20, lineHeight: 1);
    final clipboard = mockClipboard(tester);
    final page = ElSelectionController();
    final preview = ElSelectionController();
    final code = [for (var i = 0; i < 20; i++) 'code line $i'].join('\n');
    addTearDown(page.dispose);
    addTearDown(preview.dispose);
    var copies = 0;
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 640,
          height: 400,
          child: ElDocsSelection(
            controller: page,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ElScroll.sliver(
                    slivers: [
                      ElSliverList(
                        stretch: true,
                        children: [
                          const ElView(key: intro, style: body, child: 'intro text'),
                          // 代码预览：自带文档根，只读代码视图 + 不可选的复制按钮。
                          ElDocsSelection(
                            controller: preview,
                            child: Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 22),
                                  child: SizedBox(
                                    height: 100,
                                    child: ElView(
                                      key: const ValueKey('source'),
                                      style: const ElStyle(fontFamily: 'Ahem', fontSize: 10, lineHeight: 1),
                                      child: code,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 8,
                                  child: ElView(
                                    key: copyButton,
                                    style: const ElStyle(fontSize: 10, lineHeight: 1, userSelect: ElUserSelect.none),
                                    event: ElEvent(onTap: (_) => copies++),
                                    child: '复制代码',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const ElView(key: next, style: body, child: 'next paragraph'),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      ElView(key: toc1, style: body, child: 'toc one'),
                      ElView(key: toc2, style: body, child: 'toc two'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    Offset codeAt(int offset) {
      final lines = code.substring(0, offset).split('\n');
      return tester.getTopLeft(find.byKey(const ValueKey('source'))) +
          Offset(lines.last.length * 10, (lines.length - 1) * 10 + 5);
    }

    final copied = <String?>[];

    // 1. 从说明文字拖到代码中间：文字和前几行代码高亮，复制得到"文字\n代码片段"。
    final middle = code.indexOf('code line 2') + 5;
    await mouseDrag(tester, textStart(tester, find.byKey(intro)), codeAt(middle));
    expect(page.text, 'intro text\n${code.substring(0, middle)}');
    expect(preview.text, code.substring(0, middle));
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    copied.add(clipboard());
    expect(clipboard(), 'intro text\n${code.substring(0, middle)}');

    // 2. 点一下代码再 Ctrl+A：只选整段代码（含代码视图里滚出去的行），Ctrl+C 复制整段。
    await mouseClick(tester, codeAt(code.indexOf('code line 1') + 2));
    await pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(page.text, code);
    expect(preview.text, code);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    copied.add(clipboard());
    expect(clipboard(), code);

    // 3. 点一下正文再 Ctrl+A：整页正文、全部代码和目录（按文档序）。
    await mouseClick(tester, glyphCenter(tester, find.byKey(intro), 2));
    await pressCommand(tester, LogicalKeyboardKey.keyA);
    final whole = 'intro text\n$code\nnext paragraph\ntoc one\ntoc two';
    expect(page.text, whole);
    expect(preview.text, code);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    copied.add(clipboard());
    expect(clipboard(), whole);

    // 4. 在代码里按下拖到下一段正文：连续选中；焦点仍在代码，Ctrl+A 按代码作用域。
    final from = code.indexOf('code line 3') + 2;
    await mouseDrag(tester, codeAt(from), caretPoint(tester, find.byKey(next), 14, after: true));
    expect(page.text, '${code.substring(from)}\nnext paragraph');
    expect(preview.text, code.substring(from));
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    copied.add(clipboard());
    await pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(page.text, code);

    // 5. 复制按钮 userSelect none：在其上起手不开始选区，点击照常触发。
    page.clear();
    await tester.pump();
    await mouseDrag(
      tester,
      tester.getCenter(find.byKey(copyButton)),
      caretPoint(tester, find.byKey(next), 14, after: true),
    );
    expect(page.hasSelection, isFalse);
    final before = copies;
    await mouseClick(tester, tester.getCenter(find.byKey(copyButton)));
    expect(copies, before + 1);

    // 6. 目录与正文在同一个根里、按文档序排在正文之后：从正文横拖进入目录属于正常文档序。
    await mouseDrag(tester, textStart(tester, find.byKey(next)), textEnd(tester, find.byKey(toc1)));
    expect(page.text, 'next paragraph\ntoc one');
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    copied.add(clipboard());

    for (final text in copied) {
      expect(text, isNot(contains('复制代码')), reason: '复制按钮文字不进入任何复制结果');
    }
  });
}
