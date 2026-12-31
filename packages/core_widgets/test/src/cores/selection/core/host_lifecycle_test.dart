import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../../div/support/el_finders.dart' show ElTextFinders;
import '../support/components.dart' show TestSelectionComponents;

const _bodyKey = ValueKey<String>('host-test-body');

class _Backend implements SelectionBackend {
  _Backend({this.collapsed = false}) {
    _publish();
  }

  final endpoints = ValueNotifier<SelectionEndpointsInfo?>(null);
  final geometryChanged = ValueNotifier(0);
  @override
  final Object bindingIdentity = Object();
  bool disposed = false;
  bool collapsed;
  bool canCopy = true;
  bool canPaste = false;
  String text = 'alpha beta';
  int copies = 0;
  int cuts = 0;
  int pastes = 0;
  int allSelections = 0;
  int textReads = 0;
  double shift = 0;

  void _publish() {
    endpoints.value = (
      start: (
        handleColor: null,
        side: SelectionHandleSide.start,
        globalPosition: Offset(100 + shift, 100),
        lineHeight: 20,
        visible: true,
        textDirection: TextDirection.ltr,
      ),
      end: (
        handleColor: null,
        side: SelectionHandleSide.end,
        globalPosition: Offset((collapsed ? 100 : 180) + shift, 100),
        lineHeight: 20,
        visible: true,
        textDirection: TextDirection.ltr,
      ),
      dockViewport: null,
      toolbarAnchor: null,
      isCollapsed: collapsed,
      fieldBounds: const Rect.fromLTWH(0, 0, 800, 600),
    );
  }

  void changeGeometry() {
    shift += 5;
    _publish();
  }

  void expandRange() {
    collapsed = false;
    _publish();
  }

  String readText() {
    textReads++;
    return text;
  }

  void dispose() {
    disposed = true;
    endpoints.dispose();
    geometryChanged.dispose();
  }

  @override
  bool get attached => !disposed;
  @override
  bool get enabled => !disposed;
  @override
  bool get supportsCaret => true;
  @override
  bool get isCollapsed => collapsed;
  @override
  ValueListenable<SelectionEndpointsInfo?> get endpointsListenable => endpoints;
  @override
  Iterable<Listenable> get geometryDependencies => [geometryChanged];
  @override
  SelectionHit? hitTest(Offset global, {bool secondary = false}) => SelectionHit(value: bindingIdentity);
  @override
  bool isPositionSelected(Offset global) => true;
  @override
  Object? prepareSelection(SelectionHit hit, SelectionUnit unit, {required bool extendFromAnchor}) => hit.value;
  @override
  bool isAnchorValid(Object anchor) => !disposed && identical(anchor, bindingIdentity);
  @override
  bool applySelection(Object anchor, Offset global, {required bool initial, required bool tap}) => false;
  @override
  Object? prepareHandle(SelectionHandleSide side) => bindingIdentity;
  @override
  ({bool changed, SelectionHandleSide side}) moveHandle(Object anchor, SelectionHandleSide side, Offset global) =>
      (changed: false, side: side);
  @override
  Object? capturePosition(SelectionHandleSide side) => bindingIdentity;
  @override
  bool restorePosition(Object anchor, SelectionHandleSide side, Object position) => true;
  @override
  List<SelectionScrollTarget> scrollTargets(SelectionHit? origin) => const [];
  @override
  void refreshGeometry() {}
  @override
  SelectionMagnifierFocus? magnifierLineGeometry(SelectionHandleSide? side) => null;
  @override
  void clearSelection() => endpoints.value = null;
}

class _ActionButton extends StatelessWidget {
  const _ActionButton(this.item);

  final MenuItem item;

  @override
  Widget build(BuildContext context) => Div(
    event: Event(onTap: item.onPressed == null ? null : (_) => item.onPressed!()),
    child: Div(
      style: Style(padding: const EdgeInsets.all(8)),
      child: Text(_name(item)),
    ),
  );
}

class _Appearance extends SelectionStyle {
  _Appearance({this.handleBuilder = _buildHandle, this.hideToolbar = false});
  final bool hideToolbar;
  final List<MenuItem> lastItems = [];

  @override
  final SelectionHandleBuilder? handleBuilder;

  static SelectionHandleSpec _buildHandle(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  }) => (
    child: Div(
      key: ValueKey('custom-${direction == .center ? "collapsed" : direction.name}'),
      style: Style(bgColor: color),
    ),
    size: const Size(20, 30),
    anchor: const Offset(10, 4),
  );

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => hideToolbar
      ? null
      : (context, state) =>
            SelectionMenus.toolbarWith(state, items: SelectionMenus.items(context, state), builder: _toolbar);

  Widget _toolbar(BuildContext context, List<MenuItem> items, {required bool isAbove}) {
    lastItems
      ..clear()
      ..addAll(items);
    return Div(
      style: Style(bgColor: const Color(0xFFFFFFFF)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [for (final item in items) _ActionButton(item)]),
    );
  }

  VoidCallback action(ContextMenuButtonType type) =>
      lastItems.firstWhere((item) => _name(item) == type.name).onPressed!;
}

String _name(MenuItem item) => switch (item.title) {
  'Copy' => 'copy',
  'Cut' => 'cut',
  'Paste' => 'paste',
  'Select all' => 'selectAll',
  _ => item.title.toString(),
};

class _Harness extends StatefulWidget {
  const _Harness({super.key, required this.backend, this.transition, this.body});

  final _Backend backend;
  final ValueNotifier<TransitionStyle?>? transition;
  final Widget? body;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  var appearance = _Appearance();
  final actionsChanged = ValueNotifier(0);
  final menuChanges = <bool>[];
  final extents = <({double start, double end})>[];
  final sessions = <SelectionSession>[];
  final backends = <_Backend>[];
  late _Backend backend;
  late SelectionSession session;
  bool enabled = true;
  bool contextMenuEnabled = true;

  @override
  void initState() {
    super.initState();
    _bind(widget.backend);
  }

  void _bind(_Backend value) {
    backend = value;
    backends.add(value);
    session = SelectionSession(value, policy: SelectionSessionPolicy());
    sessions.add(session);
    session.attach();
  }

  void replace(_Backend value) => setState(() => _bind(value));
  void setEnabled(bool value) => setState(() => enabled = value);
  void refreshAppearance() => setState(() {});

  SelectionActions _actions({required bool toolbar}) {
    final target = backend;
    return SelectionActions(
      copy: () => target.copies++,
      cut: () => target.cuts++,
      paste: () => target.pastes++,
      selectAll: () => target.allSelections++,
      canCopy: target.canCopy,
      canCut: false,
      canPaste: target.canPaste,
      selectedText: target.readText,
      dismiss: () {},
    );
  }

  @override
  void dispose() {
    for (final value in sessions) {
      value.dispose();
    }
    for (final value in backends) {
      value.dispose();
    }
    actionsChanged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Components.instance = TestSelectionComponents(appearance);
    return App(
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        textStyle: const flutter.TextStyle(color: Color(0xFF000000), fontSize: 14),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) => builder(context),
        ),
        builder: (_, navigator) => navigator!,
        home: Div(
          style: const .new(alignment: .topLeft),
          child: SelectionHost(
            session: session,
            enabled: enabled,
            visibility: (handles: true, magnifier: true, toolbar: true, contextMenu: contextMenuEnabled),
            handleColor: const .new(0xFF0000FF),
            actions: _actions,
            actionsListenable: actionsChanged,
            transitionListenable: widget.transition,
            onContextMenuChanged: menuChanges.add,
            onHandleExtentsChanged: extents.add,
            child:
                widget.body ??
                Div(
                  key: _bodyKey,
                  style: const .new(width: 320, height: 200, bgColor: .new(0xFFFFFFFF)),
                  event: session.events,
                  child: const Div(
                    style: .new(width: '100%', height: '100%'),
                  ),
                ),
          ),
        ),
      ),
    );
  }
}

Future<void> _openMenu(WidgetTester tester) async {
  final gesture = await tester.startGesture(
    tester.getTopLeft(find.byKey(_bodyKey)) + const Offset(50, 50),
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await gesture.up();
  await tester.pumpAndSettle();
}

Finder _handles() => find.byWidgetPredicate(
  (widget) =>
      const [ValueKey('custom-collapsed'), ValueKey('custom-left'), ValueKey('custom-right')].contains(widget.key),
);

void main() {
  MenuItem copyItem(WidgetTester tester) =>
      tester.widget<Menu>(find.byType(Menu)).items.singleWhere((item) => item.shortcut == Shortcut.copy);

  for (final hideAll in [false, true]) {
    testWidgets('移除${hideAll ? "全部反馈" : "句柄"}后结束在途拖动并清空热区', (tester) async {
      final key = GlobalKey<_HarnessState>();
      await tester.pumpWidget(_Harness(key: key, backend: _Backend()));
      final state = key.currentState!;
      state.session.showChrome(toolbar: false);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(_handles().first), kind: PointerDeviceKind.touch);
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(state.session.dragInfoListenable.value, isNotNull);
      state.appearance = _Appearance(handleBuilder: null, hideToolbar: hideAll);
      state.refreshAppearance();
      await tester.pumpAndSettle();
      expect(_handles(), findsNothing);
      expect(state.session.dragInfoListenable.value, isNull);
      expect(state.extents.last, (start: 0.0, end: 0.0));
      await gesture.up();
      await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  }
  testWidgets('右键菜单和工具条独立开关，禁用菜单关闭当前面板并废弃旧命令', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_Harness(key: key, backend: _Backend()));
    final state = key.currentState!;
    state.appearance = _Appearance(hideToolbar: true);
    state.refreshAppearance();
    await tester.pump();
    state.session.showChrome();
    await tester.pumpAndSettle();
    expect(find.elText('copy'), findsNothing);
    expect(_handles(), findsNWidgets(2));
    expect(state.backend.textReads, 0);
    await _openMenu(tester);
    expect(state.session.contextMenuOpen, isTrue);
    expect(find.byType(Menu), findsOneWidget);
    final oldAction = copyItem(tester).onPressed!;

    state.contextMenuEnabled = false;
    state.refreshAppearance();
    await tester.pumpAndSettle();
    expect(state.session.contextMenuOpen, isFalse);
    expect(find.byType(Menu), findsNothing);
    oldAction();
    expect(state.backend.copies, 0);
    await _openMenu(tester);
    expect(state.session.contextMenuOpen, isFalse);

    state.appearance = _Appearance();
    state.session.showChrome();
    state.refreshAppearance();
    await tester.pumpAndSettle();
    expect(find.elText('copy'), findsOneWidget);
    expect(state.session.contextMenuOpen, isFalse);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  testWidgets('idle 阶段正文同步构建时更新过渡，不反向重建 SelectionHost', (tester) async {
    final transition = ValueNotifier<TransitionStyle?>(null);
    addTearDown(transition.dispose);
    late StateSetter rebuild;
    final bodyKey = GlobalKey();
    var duration = 80;
    await tester.pumpWidget(
      _Harness(
        backend: _Backend(),
        transition: transition,
        body: StatefulBuilder(
          key: bodyKey,
          builder: (_, update) {
            rebuild = update;
            transition.value = .all(.new(milliseconds: duration));
            return const Div(style: Style(width: 320, height: 200));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.binding.schedulerPhase, SchedulerPhase.idle);
    // 冷启动的 attachToBuildOwner 也可在 idle 中同步构建；普通 pumpWidget 会漏掉这个阶段。
    rebuild(() => duration = 120);
    final body = bodyKey.currentContext! as Element;
    body.owner!.buildScope(body);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const Div());
  });

  testWidgets('折叠光标只绘制一只水滴，点击独立打开工具条并回报真实热区', (tester) async {
    final backend = _Backend(collapsed: true);
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_Harness(key: key, backend: backend));
    final state = key.currentState!;
    final body = tester.element(find.byKey(_bodyKey));
    state.session.showChrome(toolbar: false);
    await tester.pumpAndSettle();

    expect(_handles(), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-collapsed')), findsOneWidget);
    expect(find.elText('copy'), findsNothing);
    expect(state.extents.last, (start: 33.0, end: 0.0));
    await tester.tap(_handles());
    await tester.pumpAndSettle();
    expect(state.session.toolbarVisible, isTrue);
    expect(find.elText('copy'), findsOneWidget);

    backend.expandRange();
    await tester.pumpAndSettle();
    expect(_handles(), findsNWidgets(2));
    expect(state.extents.last, (start: 33.0, end: 33.0));
    expect(identical(body, tester.element(find.byKey(_bodyKey))), isTrue);

    state.appearance = _Appearance(
      handleBuilder: (context, {required direction, required color, required stemLength}) => direction == .left
          ? null
          : _Appearance._buildHandle(context, direction: direction, color: color, stemLength: stemLength),
    );
    state.refreshAppearance();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('custom-left')), findsNothing);
    expect(find.byKey(const ValueKey('custom-right')), findsOneWidget);
    expect(state.extents.last, (start: 0.0, end: 33.0));

    state.appearance = _Appearance(handleBuilder: null);
    state.refreshAppearance();
    await tester.pumpAndSettle();
    expect(_handles(), findsNothing);
    expect(state.extents.last, (start: 0.0, end: 0.0));
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('工具条和右键菜单共用能力，内容命令不负责关闭附属层', (tester) async {
    final backend = _Backend();
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_Harness(key: key, backend: backend));
    final state = key.currentState!;
    state.session.showChrome();
    await tester.pumpAndSettle();

    expect(find.elText('copy'), findsOneWidget);
    expect(find.elText('cut'), findsNothing);
    expect(find.elText('paste'), findsNothing);
    await tester.tap(find.elText('selectAll'));
    await tester.pumpAndSettle();
    expect(backend.allSelections, 1);
    expect(state.session.toolbarVisible, isTrue);

    backend.canPaste = true;
    state.actionsChanged.value++;
    await tester.pumpAndSettle();
    await tester.tap(find.elText('paste'));
    await tester.pumpAndSettle();
    expect(backend.pastes, 1);
    expect(state.session.toolbarVisible, isFalse);
    expect(_handles(), findsNWidgets(2));

    state.session.hideChrome();
    backend.canCopy = false;
    state.actionsChanged.value++;
    await tester.pumpAndSettle();
    await _openMenu(tester);
    expect(state.session.contextMenuOpen, isTrue);
    final copy = copyItem(tester);
    expect(copy.disabled, isTrue);
    expect(copy.onPressed, isNull);
    await tester.tap(find.elText('Paste'));
    await tester.pumpAndSettle();
    expect(backend.pastes, 2);
    expect(state.session.contextMenuOpen, isFalse);
    expect(state.menuChanges, [true, false]);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('同一会话连续开关时，上一轮工具条保留的回调失效', (tester) async {
    final backend = _Backend();
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_Harness(key: key, backend: backend));
    final state = key.currentState!;
    state.session.showChrome();
    await tester.pumpAndSettle();
    final stale = state.appearance.action(ContextMenuButtonType.copy);
    state.session
      ..hideToolbar()
      ..showChrome();
    await tester.pumpAndSettle();
    stale();
    expect(backend.copies, 0);
    expect(state.session.toolbarVisible, isTrue);
    state.appearance.action(ContextMenuButtonType.copy)();
    await tester.pumpAndSettle();
    expect(backend.copies, 1);
    expect(state.session.toolbarVisible, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('禁用、替换会话和卸载关闭菜单，并使旧菜单项失效', (tester) async {
    final first = _Backend();
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_Harness(key: key, backend: first));
    final state = key.currentState!;
    final firstSession = state.session;
    await _openMenu(tester);
    final firstCopy = copyItem(tester).onPressed!;

    final second = _Backend();
    state.replace(second);
    await tester.pumpAndSettle();
    expect(firstSession.contextMenuOpen, isFalse);
    expect(find.byType(Menu), findsNothing);
    firstCopy();
    expect(first.copies, 0);

    await _openMenu(tester);
    expect(state.session.contextMenuOpen, isTrue);
    firstSession.showChrome();
    first.changeGeometry();
    await tester.pumpAndSettle();
    expect(state.session.contextMenuOpen, isTrue);
    expect(_handles(), findsNothing);
    final disabledCopy = copyItem(tester).onPressed!;

    state.setEnabled(false);
    await tester.pumpAndSettle();
    expect(state.session.contextMenuOpen, isFalse);
    expect(find.byType(Menu), findsNothing);
    disabledCopy();
    expect(second.copies, 0);

    state.setEnabled(true);
    await tester.pumpAndSettle();
    await _openMenu(tester);
    final unmountedCopy = copyItem(tester).onPressed!;
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
    unmountedCopy();
    await tester.pump();
    expect(second.copies, 0);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('端点几何变化不重新提取选中文本，内容通知才使文本缓存失效', (tester) async {
    final backend = _Backend();
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_Harness(key: key, backend: backend));
    final state = key.currentState!;
    state.session.showChrome();
    await tester.pumpAndSettle();
    // 默认命令无需提取正文；只有自定义命令读取 selectedText 时才生成快照。
    String? selectedText() =>
        tester.widget<SelectionMenuPositioned>(find.byType(SelectionMenuPositioned)).state.selectedText;
    expect(backend.textReads, 0);
    expect(selectedText(), 'alpha beta');
    expect(backend.textReads, 1);

    for (var i = 0; i < 3; i++) {
      backend.changeGeometry();
      await tester.pumpAndSettle();
      expect(selectedText(), 'alpha beta');
    }
    expect(backend.textReads, 1);
    backend.text = 'updated selection';
    state.actionsChanged.value++;
    await tester.pumpAndSettle();
    expect(selectedText(), 'updated selection');
    expect(backend.textReads, 2);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
