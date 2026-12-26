import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../../../../support/ui.dart';
import '../support/el_test_app.dart';
import '../support/overlay.dart';
import '../support/portal.dart';

const _pageTopKey = ValueKey('page-top');
const _pageBottomKey = ValueKey('page-bottom');
const _dialogTextKey = ValueKey('dialog-text');
const _popoverTextKey = ValueKey('popover-text');
const _islandText = 'island content';
const _islandTextKey = ValueKey('island-text');
const _popoverTailKey = ValueKey('popover-tail');
const _mutableFirstKey = ValueKey('mutable-first');
const _mutableMiddleKey = ValueKey('mutable-middle');
const _mutableLastKey = ValueKey('mutable-last');
const _richPopoverKey = ValueKey('rich-popover');
const _richAtomKey = ValueKey('rich-atom');
ValueKey<String> _virtualRowKey(int index) => ValueKey<String>('nested-virtual-row-$index');

Widget _app(SelectionController pageController) {
  return ElTestApp(
    home: ElTestOverlay(
      child: ElTestPortal(
        child: DocsSelection(
          controller: pageController,
          child: const Div(
            style: Style(width: 520, height: 420, alignment: .topLeft),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Div(key: _pageTopKey, child: 'page alpha'),
                Div(style: Style(height: 260)),
                Div(key: _pageBottomKey, child: 'page omega'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

ElTestPortalState _showDialog(WidgetTester tester) {
  final context = tester.element(find.byKey(_pageTopKey));
  return ElTestPortal.of(context).show(
    align: Alignment.topLeft,
    offset: const Offset(24, 24),
    builder: (_) => DocsSelection(
      child: const Div(
        style: Style(width: 360, height: 260, alignment: .topLeft),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Div(key: _dialogTextKey, child: 'dialog alpha'),
            Div(style: Style(height: 200)),
          ],
        ),
      ),
    ),
  );
}

ElTestPortalState _showPopover(WidgetTester tester) {
  final context = tester.element(find.byKey(_dialogTextKey));
  return ElTestPortal.of(context).show(
    align: Alignment.topLeft,
    offset: const Offset(56, 72),
    builder: (_) => DocsSelection(
      child: Div(
        style: const Style(width: 280, height: 150, alignment: .topLeft),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Div(key: _popoverTextKey, child: 'popover plain'),
            const SelectionIsland(
              child: Div(key: _islandTextKey, child: _islandText),
            ),
            const Div(key: _popoverTailKey, child: 'popover tail'),
          ],
        ),
      ),
    ),
  );
}

ElTestPortalState _showDynamicPopover(
  WidgetTester tester, {
  required GlobalKey<_DynamicPopoverContentState> key,
  required SelectionController popoverController,
  required bool initiallyIslandEnabled,
}) {
  final context = tester.element(find.byKey(_dialogTextKey));
  return ElTestPortal.of(context).show(
    align: Alignment.topLeft,
    offset: const Offset(56, 72),
    builder: (_) => _DynamicPopoverContent(
      key: key,
      popoverController: popoverController,
      initiallyIslandEnabled: initiallyIslandEnabled,
    ),
  );
}

class _DynamicPopoverContent extends StatefulWidget {
  const _DynamicPopoverContent({super.key, required this.popoverController, required this.initiallyIslandEnabled});

  final SelectionController popoverController;
  final bool initiallyIslandEnabled;

  @override
  State<_DynamicPopoverContent> createState() => _DynamicPopoverContentState();
}

class _DynamicPopoverContentState extends State<_DynamicPopoverContent> {
  late bool islandEnabled;

  @override
  void initState() {
    super.initState();
    islandEnabled = widget.initiallyIslandEnabled;
  }

  void setIslandEnabled(bool value) => setState(() => islandEnabled = value);

  @override
  Widget build(BuildContext context) {
    return DocsSelection(
      controller: widget.popoverController,
      child: Div(
        style: const Style(width: 280, height: 150, alignment: .topLeft),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Div(key: _popoverTextKey, child: 'popover plain'),
            SelectionIsland(
              enabled: islandEnabled,
              child: const Div(key: _islandTextKey, child: _islandText),
            ),
            const Div(key: _popoverTailKey, child: 'popover tail'),
          ],
        ),
      ),
    );
  }
}

ElTestPortalState _showMutablePopover(
  WidgetTester tester, {
  required GlobalKey<_MutablePopoverContentState> key,
  required SelectionController controller,
}) {
  final context = tester.element(find.byKey(_dialogTextKey));
  return ElTestPortal.of(context).show(
    align: Alignment.topLeft,
    offset: const Offset(56, 72),
    builder: (_) => _MutablePopoverContent(key: key, controller: controller),
  );
}

class _MutablePopoverContent extends StatefulWidget {
  const _MutablePopoverContent({super.key, required this.controller});

  final SelectionController controller;

  @override
  State<_MutablePopoverContent> createState() => _MutablePopoverContentState();
}

class _MutablePopoverContentState extends State<_MutablePopoverContent> {
  bool showMiddle = true;

  void setMiddleVisible(bool value) => setState(() => showMiddle = value);

  @override
  Widget build(BuildContext context) {
    return DocsSelection(
      controller: widget.controller,
      child: Div(
        style: const Style(width: 280, height: 150, alignment: .topLeft),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Div(key: _mutableFirstKey, child: 'alpha item'),
            if (showMiddle) const Div(key: _mutableMiddleKey, child: 'bravo item'),
            const Div(key: _mutableLastKey, child: 'charlie item'),
          ],
        ),
      ),
    );
  }
}

ElTestPortalState _showRichPopover(WidgetTester tester, SelectionController controller) {
  final context = tester.element(find.byKey(_dialogTextKey));
  return ElTestPortal.of(context).show(
    align: Alignment.topLeft,
    offset: const Offset(56, 72),
    builder: (_) => DocsSelection(
      controller: controller,
      child: const Div(
        key: _richPopoverKey,
        style: Style(width: 300, height: 80, alignment: .topLeft, fontSize: 14, lineHeight: 1.5),
        child: [
          'rich ',
          TextSpan(
            text: 'inline',
            style: flutter.TextStyle(color: Color(0xff0066cc)),
          ),
          ' ',
          TextSpan(
            children: [
              TextSpan(text: 'span '),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Div(key: _richAtomKey, style: Style(width: 8, height: 8)),
              ),
              TextSpan(text: ' atom'),
            ],
          ),
        ],
      ),
    ),
  );
}

ElTestPortalState _showVirtualPopover(
  WidgetTester tester, {
  required SelectionController popoverController,
  required ScrollController scrollController,
}) {
  final context = tester.element(find.byKey(_dialogTextKey));
  return ElTestPortal.of(context).show(
    align: Alignment.topLeft,
    offset: const Offset(56, 72),
    builder: (_) => Div(
      style: Style(width: 300, height: 120),
      child: DocsSelection(
        controller: popoverController,
        child: Scroll.sliver(
          controller: scrollController,
          scrollCacheExtent: .pixels(0),
          physics: ClampingScrollPhysics(),
          slivers: [
            MountedSliver(
              itemCount: 40,
              itemBuilder: (context, index) => Div(
                key: _virtualRowKey(index),
                style: const Style(width: 260, height: 32),
                child: 'virtual row $index',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

SelectionParticipant _participant(WidgetTester tester, Key key) {
  return selectionParticipantOf(tester.renderObject(find.byKey(key)))!;
}

RenderSelectionView _rootOf(WidgetTester tester, Key key) {
  return _participant(tester, key).registrar! as RenderSelectionView;
}

TextRange? _rangeOf(WidgetTester tester, Key key) {
  return _participant(tester, key).currentSelectionRange;
}

Future<void> _mouseDrag(WidgetTester tester, Offset from, Offset to) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(gesture.removePointer);
  await gesture.down(from);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(to);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
}

Future<void> _buildFourLayerCase(WidgetTester tester, {required SelectionController pageController}) async {
  await tester.pumpWidget(_app(pageController));
  _showDialog(tester);
  await tester.pump();
  await tester.pump();
  _showPopover(tester);
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('四层嵌套：popover 顺向拖选贯穿选区岛，不下溢到 dialog/page', (tester) async {
    final pageController = SelectionController();
    addTearDown(pageController.dispose);
    await _buildFourLayerCase(tester, pageController: pageController);

    final popoverRoot = _rootOf(tester, _popoverTextKey);
    final dialogRoot = _rootOf(tester, _dialogTextKey);
    final pageRoot = _rootOf(tester, _pageTopKey);
    expect(popoverRoot, isNot(same(dialogRoot)));
    expect(dialogRoot, isNot(same(pageRoot)));

    final from = tester.getRect(find.byKey(_popoverTextKey)).centerLeft + const Offset(1, 0);
    final to = tester.getRect(find.byKey(_popoverTailKey)).centerRight - const Offset(1, 0);
    await _mouseDrag(tester, from, to);

    expect(popoverRoot.selectionInfo, 'popover plain\n$_islandText\npopover tail');
    expect(_rangeOf(tester, _popoverTextKey), const TextRange(start: 0, end: 13));
    expect(_rangeOf(tester, _islandTextKey), TextRange(start: 0, end: _islandText.length));
    expect(_rangeOf(tester, _popoverTailKey), const TextRange(start: 0, end: 12));
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);
  });

  testWidgets('四层嵌套：popover 反向拖选同样贯穿选区岛', (tester) async {
    final pageController = SelectionController();
    addTearDown(pageController.dispose);
    await _buildFourLayerCase(tester, pageController: pageController);

    final popoverRoot = _rootOf(tester, _popoverTailKey);
    final from = tester.getRect(find.byKey(_popoverTailKey)).centerRight - const Offset(1, 0);
    final to = tester.getRect(find.byKey(_popoverTextKey)).centerLeft + const Offset(1, 0);
    await _mouseDrag(tester, from, to);

    expect(popoverRoot.selectionInfo, 'popover plain\n$_islandText\npopover tail');
    expect(_rangeOf(tester, _popoverTailKey), const TextRange(start: 0, end: 12));
    expect(_rangeOf(tester, _islandTextKey), TextRange(start: 0, end: _islandText.length));
    expect(_rangeOf(tester, _popoverTextKey), const TextRange(start: 0, end: 13));
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);
  });

  testWidgets('四层嵌套：关闭 dialog owner 递归清理 popover 选区，不恢复到底层', (tester) async {
    final pageController = SelectionController();
    addTearDown(pageController.dispose);
    await tester.pumpWidget(_app(pageController));
    final dialogEntry = _showDialog(tester);
    await tester.pump();
    await tester.pump();
    _showPopover(tester);
    await tester.pump();
    await tester.pump();

    final popoverRoot = _rootOf(tester, _popoverTextKey);
    final from = tester.getRect(find.byKey(_popoverTextKey)).centerLeft + const Offset(1, 0);
    final to = tester.getRect(find.byKey(_popoverTailKey)).centerRight - const Offset(1, 0);
    await _mouseDrag(tester, from, to);
    expect(popoverRoot.selectionInfo, 'popover plain\n$_islandText\npopover tail');
    expect(pageController.text, isNull);

    dialogEntry.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(find.byKey(_dialogTextKey), findsNothing);
    expect(find.byKey(_popoverTextKey), findsNothing);
    expect(find.byKey(_islandTextKey), findsNothing);
    expect(find.byKey(_popoverTailKey), findsNothing);
    expect(pageController.text, isNull);
  });

  testWidgets('四层嵌套：SelectionIsland.enabled 动态切换只改变内部起手权', (tester) async {
    final pageController = SelectionController();
    final popoverController = SelectionController();
    final dynamicKey = GlobalKey<_DynamicPopoverContentState>();
    addTearDown(pageController.dispose);
    addTearDown(popoverController.dispose);
    await tester.pumpWidget(_app(pageController));
    _showDialog(tester);
    await tester.pump();
    await tester.pump();
    _showDynamicPopover(tester, key: dynamicKey, popoverController: popoverController, initiallyIslandEnabled: true);
    await tester.pump();
    await tester.pump();

    final popoverRoot = _rootOf(tester, _popoverTextKey);
    expect(_rootOf(tester, _islandTextKey), same(popoverRoot));
    final islandStart = tester.getRect(find.byKey(_islandTextKey)).centerLeft + const Offset(1, 0);
    final islandEnd = tester.getRect(find.byKey(_islandTextKey)).centerRight - const Offset(1, 0);
    final popoverTailEnd = tester.getRect(find.byKey(_popoverTailKey)).centerRight - const Offset(1, 0);
    await _mouseDrag(tester, islandStart, popoverTailEnd);
    expect(popoverController.text, isNull, reason: '选区岛内起手时 popover 外层必须弃权');

    dynamicKey.currentState!.setIslandEnabled(false);
    await tester.pump();
    expect(_rootOf(tester, _islandTextKey), same(popoverRoot));
    await _mouseDrag(tester, islandStart, popoverTailEnd);
    expect(popoverController.text, '$_islandText\npopover tail');
    expect(popoverRoot.selectionInfo, '$_islandText\npopover tail');
    expect(_rangeOf(tester, _islandTextKey), TextRange(start: 0, end: _islandText.length));
    expect(_rangeOf(tester, _popoverTailKey), const TextRange(start: 0, end: 12));
    expect(pageController.text, isNull);

    popoverRoot.clearSelection();
    dynamicKey.currentState!.setIslandEnabled(true);
    await tester.pump();
    expect(_rootOf(tester, _islandTextKey), same(popoverRoot));
    final popoverStart = tester.getRect(find.byKey(_popoverTextKey)).centerLeft + const Offset(1, 0);
    await _mouseDrag(tester, popoverStart, popoverTailEnd);
    expect(popoverRoot.selectionInfo, 'popover plain\n$_islandText\npopover tail');
    expect(_rangeOf(tester, _popoverTextKey), const TextRange(start: 0, end: 13));
    expect(_rangeOf(tester, _islandTextKey), TextRange(start: 0, end: _islandText.length));
    expect(_rangeOf(tester, _popoverTailKey), const TextRange(start: 0, end: 12));
    popoverRoot.clearSelection();

    await _mouseDrag(tester, islandStart, islandEnd);
    expect(popoverController.text, isNull);
    expect(_rangeOf(tester, _popoverTextKey), isNull);
    expect(_rangeOf(tester, _islandTextKey), isNull);
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);
  });

  testWidgets('四层嵌套：selection 中删除/插入 participant 后范围按现存文档序更新', (tester) async {
    final pageController = SelectionController();
    final popoverController = SelectionController();
    final mutableKey = GlobalKey<_MutablePopoverContentState>();
    addTearDown(pageController.dispose);
    addTearDown(popoverController.dispose);
    await tester.pumpWidget(_app(pageController));
    _showDialog(tester);
    await tester.pump();
    await tester.pump();
    _showMutablePopover(tester, key: mutableKey, controller: popoverController);
    await tester.pump();
    await tester.pump();

    final root = _rootOf(tester, _mutableFirstKey);
    final from = tester.getRect(find.byKey(_mutableFirstKey)).centerLeft + const Offset(1, 0);
    final to = tester.getRect(find.byKey(_mutableLastKey)).centerRight - const Offset(1, 0);
    await _mouseDrag(tester, from, to);
    expect(popoverController.text, 'alpha item\nbravo item\ncharlie item');
    expect(root.selectionInfo, 'alpha item\nbravo item\ncharlie item');
    expect(_rangeOf(tester, _mutableFirstKey), const TextRange(start: 0, end: 10));
    expect(_rangeOf(tester, _mutableMiddleKey), const TextRange(start: 0, end: 10));
    expect(_rangeOf(tester, _mutableLastKey), const TextRange(start: 0, end: 12));
    expect(pageController.text, isNull);

    mutableKey.currentState!.setMiddleVisible(false);
    await tester.pump();
    expect(find.byKey(_mutableMiddleKey), findsNothing);
    expect(popoverController.text, 'alpha item\ncharlie item');
    expect(root.selectionInfo, 'alpha item\ncharlie item');
    expect(_rangeOf(tester, _mutableFirstKey), const TextRange(start: 0, end: 10));
    expect(_rangeOf(tester, _mutableLastKey), const TextRange(start: 0, end: 12));
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);

    mutableKey.currentState!.setMiddleVisible(true);
    await tester.pump();
    await tester.pump();
    expect(_rootOf(tester, _mutableMiddleKey), same(root));
    expect(popoverController.text, 'alpha item\nbravo item\ncharlie item');
    expect(root.selectionInfo, 'alpha item\nbravo item\ncharlie item');
    expect(_rangeOf(tester, _mutableFirstKey), const TextRange(start: 0, end: 10));
    expect(_rangeOf(tester, _mutableMiddleKey), const TextRange(start: 0, end: 10));
    expect(_rangeOf(tester, _mutableLastKey), const TextRange(start: 0, end: 12));
    expect(pageController.text, isNull);
  });

  testWidgets('四层嵌套：popover 富文本 inline/atomic 只写入自身 root', (tester) async {
    final pageController = SelectionController();
    final popoverController = SelectionController();
    addTearDown(pageController.dispose);
    addTearDown(popoverController.dispose);
    await tester.pumpWidget(_app(pageController));
    _showDialog(tester);
    await tester.pump();
    await tester.pump();
    _showRichPopover(tester, popoverController);
    await tester.pump();
    await tester.pump();

    final root = _rootOf(tester, _richPopoverKey);
    final render = tester.renderObject<RenderDiv>(find.byKey(_richPopoverKey));
    final engine = (render.content as TextEngine?)!;
    final text = engine.painterForTest.text!.toPlainText();
    expect(text, 'rich inline span ￼ atom');

    expect(engine.structure.spans, hasLength(1));
    expect(find.byKey(_richAtomKey), findsOneWidget);

    final firstBox = (render.content as TextEngine?)!.getBoxesForSelectionForTest(0, 1).first.toRect();
    final atomEnd = text.indexOf('atom') + 'atom'.length;
    final lastBox = (render.content as TextEngine?)!.getBoxesForSelectionForTest(atomEnd - 1, atomEnd).last.toRect();
    await _mouseDrag(
      tester,
      render.localToGlobal(render.contentOrigin + firstBox.centerLeft + const Offset(1, 0)),
      render.localToGlobal(render.contentOrigin + lastBox.centerRight - const Offset(1, 0)),
    );
    expect(popoverController.text, 'rich inline span  atom');
    expect(root.selectionInfo, 'rich inline span  atom');
    expect(_rangeOf(tester, _richPopoverKey), const TextRange(start: 0, end: 23));
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);
  });

  testWidgets('四层嵌套：popover 当前虚拟行可重新拖选且不下溢', (tester) async {
    final pageController = SelectionController();
    final popoverController = SelectionController();
    final scrollController = ScrollController();
    addTearDown(pageController.dispose);
    addTearDown(popoverController.dispose);
    addTearDown(scrollController.dispose);
    await tester.pumpWidget(_app(pageController));
    _showDialog(tester);
    await tester.pump();
    await tester.pump();
    _showVirtualPopover(tester, popoverController: popoverController, scrollController: scrollController);
    await tester.pump();
    await tester.pump();

    final root = _rootOf(tester, _virtualRowKey(1));
    final first = _participant(tester, _virtualRowKey(1));
    expect(first.registrar!, same(root));

    scrollController.jumpTo(640);
    await tester.pump();
    expect(find.byKey(_virtualRowKey(1)), findsNothing);
    expect(find.byKey(_virtualRowKey(2)), findsNothing);
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);

    scrollController.jumpTo(0);
    await tester.pump();
    final remounted = _participant(tester, _virtualRowKey(1));
    expect(remounted, isNot(same(first)), reason: '销毁后新节点按普通挂载重新参与');
    expect(remounted.registrar!, same(root));

    final from = tester.getRect(find.byKey(_virtualRowKey(1))).centerLeft + const Offset(1, 0);
    final to = tester.getRect(find.byKey(_virtualRowKey(2))).centerRight - const Offset(1, 0);
    await _mouseDrag(tester, from, to);
    expect(popoverController.text, 'virtual row 1\nvirtual row 2');
    expect(_rangeOf(tester, _virtualRowKey(1)), const TextRange(start: 0, end: 13));
    expect(_rangeOf(tester, _virtualRowKey(2)), const TextRange(start: 0, end: 13));
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);
  });

  testWidgets('四层嵌套：选区岛内起手拖向同层或祖先均不写入任何选区', (tester) async {
    final pageController = SelectionController();
    addTearDown(pageController.dispose);
    await _buildFourLayerCase(tester, pageController: pageController);

    final popoverRoot = _rootOf(tester, _popoverTextKey);
    final blockRect = tester.getRect(find.byKey(_islandTextKey));
    await _mouseDrag(
      tester,
      blockRect.centerLeft + const Offset(1, 0),
      tester.getRect(find.byKey(_dialogTextKey)).centerRight - const Offset(1, 0),
    );
    expect(popoverRoot.selectionInfo, isNull);
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(pageController.text, isNull);

    await _mouseDrag(
      tester,
      blockRect.centerRight - const Offset(1, 0),
      tester.getRect(find.byKey(_popoverTextKey)).centerLeft + const Offset(1, 0),
    );
    expect(popoverRoot.selectionInfo, isNull);
    expect(_rangeOf(tester, _popoverTextKey), isNull);
    expect(_rangeOf(tester, _popoverTailKey), isNull);
    expect(_rangeOf(tester, _dialogTextKey), isNull);
    expect(_rangeOf(tester, _pageTopKey), isNull);
    expect(pageController.text, isNull);
  });
}
