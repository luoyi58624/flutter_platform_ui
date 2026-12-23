import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/selection/core/core.dart' show selectionParticipantOf;
import 'package:base_ui/src/cores/selection/docs/index.dart' show RenderSelectionView;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'components.dart' show TestComponents;

/// 文档选区行为测试的共享手势、几何与观测工具。
///
/// 只通过鼠标 / 触摸 / 键盘与公开控制器驱动选区；观测单个内容的范围时走
/// [selectionParticipantOf]，观测附属层时走组件预设注入。

/// 越过双击窗口的间隔：连续两次独立点击之间等待它，避免被识别成连击。

const kSelectionClickGap = Duration(milliseconds: 500);

/// 鼠标从 [from] 拖到 [to]（经过中点），松开后越过双击窗口。
Future<void> mouseDrag(WidgetTester tester, Offset from, Offset to) =>
    mouseDragPath(tester, [from, Offset.lerp(from, to, 0.5)!, to]);

/// 鼠标按顺序经过 [points]：第一个点按下，最后一个点松开。
Future<void> mouseDragPath(WidgetTester tester, List<Offset> points) async {
  assert(points.length >= 2);
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.down(points.first);
  await tester.pump(const Duration(milliseconds: 16));
  for (final point in points.skip(1)) {
    await gesture.moveTo(point);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.removePointer();
  await tester.pump(kSelectionClickGap);
}

/// 鼠标在 [position] 连续点击 [count] 次（连击间隔 40ms），结束后越过双击窗口。
///
/// [shift] 为 true 时整个过程按住 Shift。
Future<void> mouseClick(WidgetTester tester, Offset position, {int count = 1, bool shift = false}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  for (var index = 0; index < count; index++) {
    await gesture.down(position);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 40));
  }
  await gesture.removePointer();
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump(kSelectionClickGap);
}

/// 鼠标右键点击 [position]。
Future<void> mouseSecondaryClick(WidgetTester tester, Offset position) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
  await gesture.down(position);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.removePointer();
  await tester.pump();
}

/// 按住 Ctrl 发送 [key]。
Future<void> pressCommand(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// 接管系统剪贴板通道，返回读取最近一次写入文本的函数；测试结束自动复原。
String? Function() mockClipboard(WidgetTester tester) {
  String? clipboard;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String?;
    if (call.method == 'Clipboard.getData') return {'text': clipboard};
    if (call.method == 'Clipboard.hasStrings') return {'value': clipboard?.isNotEmpty ?? false};
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return () => clipboard;
}

/// 等宽测试字体（每个字宽 = 字号）中插入点 [index] 附近的全局坐标。
///
/// 默认落在第 [index] 个字的左半边（解析为插入点 index）；[after] 为 true 时落在第
/// index - 1 个字的右半边，用于表示行尾等"从左侧靠近"的插入点。[glyph] 是字在屏幕上的
/// 实际宽度（含缩放），[lineHeight] 是行高，[line] 是行号（从 0 开始）。
Offset caretPoint(
  WidgetTester tester,
  Finder finder,
  int index, {
  double glyph = 20,
  double? lineHeight,
  int line = 0,
  bool after = false,
}) {
  final rect = tester.getRect(finder);
  final row = lineHeight ?? glyph;
  return Offset(rect.left + index * glyph + (after ? -1 : 1), rect.top + (line + 0.5) * row);
}

/// 等宽测试字体中第 [index] 个字的中心，用于双击、三击、长按等按字命中的操作。
Offset glyphCenter(
  WidgetTester tester,
  Finder finder,
  int index, {
  double glyph = 20,
  double? lineHeight,
  int line = 0,
}) {
  final rect = tester.getRect(finder);
  final row = lineHeight ?? glyph;
  return Offset(rect.left + (index + 0.5) * glyph, rect.top + (line + 0.5) * row);
}

/// 内容起点：第一个字的左半边。
Offset textStart(WidgetTester tester, Finder finder) => tester.getRect(finder).centerLeft + const Offset(1, 0);

/// 内容终点：最后一个字的右半边（内容盒按文字收缩时成立）。
Offset textEnd(WidgetTester tester, Finder finder) => tester.getRect(finder).centerRight - const Offset(1, 0);

/// [finder] 子树内第一个选区参与者（按 render 前序）的当前范围；没有参与者或未选中时为 null。
TextRange? participantRange(WidgetTester tester, Finder finder) {
  final elements = finder.evaluate();
  if (elements.isEmpty) return null;
  final root = elements.first.renderObject;
  if (root == null) return null;
  TextRange? result;
  var found = false;
  void visit(RenderObject node) {
    if (found) return;
    final participant = selectionParticipantOf(node);
    if (participant != null) {
      found = true;
      result = participant.currentSelectionRange;
      return;
    }
    node.visitChildren(visit);
  }

  visit(root);
  return result;
}

/// 树中全部文档根，按 render 树前序（外层在前）去重。
List<RenderSelectionView> selectionRoots(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderSelectionView>().toSet().toList();

/// [finder] 对应的 render 当前是否真正被绘制：自身已挂载，且每一层祖先都声明会绘制它。
bool isPainted(WidgetTester tester, Finder finder) {
  final elements = finder.evaluate();
  if (elements.isEmpty) return false;
  RenderObject? child = elements.first.renderObject;
  if (child == null || !child.attached) return false;
  var parent = child.parent;
  while (parent != null) {
    if (!parent.paintsChild(child!)) return false;
    child = parent;
    parent = parent.parent;
  }
  return true;
}

/// 句柄外观外包的稳定 key，按句柄类型区分。
Key probeHandleKey(TextSelectionHandleType type) => ValueKey<String>('probe-handle-${type.name}');

/// 工具条 / 右键菜单外观的稳定 key。
const probeToolbarKey = ValueKey<String>('probe-toolbar');

class SelectionProbeControls extends TestComponents {
  final _items = <ElMenuItem>[];
  final _builds = ValueNotifier(0);
  List<ElMenuItem>? get toolbarItems => _items.isEmpty ? null : _items;
  set toolbarItems(List<ElMenuItem>? value) {
    _items.clear();
    if (value != null) _items.addAll(value);
  }

  int get toolbarBuilds => _builds.value;

  @override
  ElContextMenuContentBuilder get contextMenuContentBuilder => (context, items, {required isAbove}) {
    toolbarItems = items;
    _builds.value++;
    return ElMenu(key: probeToolbarKey, items: items);
  };

  bool invoke(ContextMenuButtonType type) {
    final strings = const DefaultWidgetsLocalizations();
    final label = type == .selectAll ? strings.selectAllButtonLabel : strings.copyButtonLabel;
    final run = _items.where((item) => item.title == label).firstOrNull?.onPressed;
    run?.call();
    return run != null;
  }

  @override
  ({Widget child, Size size, Offset anchor})? Function(
    BuildContext, {
    required ElHandleDirection direction,
    required Color color,
    required double stemLength,
  })
  get handleBuilder => (context, {required direction, required stemLength, required color}) {
    final v = super.handleBuilder(context, direction: direction, stemLength: stemLength, color: color)!;
    final type = switch (direction) {
      .left => TextSelectionHandleType.left,
      .right => TextSelectionHandleType.right,
      .center => TextSelectionHandleType.collapsed,
    };
    return (child: KeyedSubtree(key: probeHandleKey(type), child: v.child), size: v.size, anchor: v.anchor);
  };

  @override
  Widget Function(BuildContext, List<ElMenuItem>, {required bool isAbove}) get floatingToolbarBuilder =>
      (context, items, {required isAbove}) {
        toolbarItems = items;
        _builds.value++;
        return const ElView(key: probeToolbarKey, style: ElStyle(width: 120, height: 32));
      };
}

Widget withSelectionProbe(ElComponents? controls, Widget child) =>
    ElComponentProvider(components: controls ?? const TestComponents(), child: child);
