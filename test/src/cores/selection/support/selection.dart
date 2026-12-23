import 'package:base_ui/base_ui.dart'
    show ElSelectionBehavior, ElSelectionConfiguration, ElSelectionHandle, ElSelectionMagnifier;

import 'behavior.dart' show TestSelectionBehavior;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/src/cores/selection/core/core.dart' show selectionParticipantOf;
import 'package:base_ui/src/cores/selection/docs/index.dart' show RenderSelectionView;

/// 文档选区行为测试的共享手势、几何与观测工具。
///
/// 只通过鼠标 / 触摸 / 键盘与公开控制器驱动选区；观测单个内容的范围时走
/// [selectionParticipantOf]，观测附属层时走公开的 [ElSelectionBehavior] 注入。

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

// 可变观测数据独立保存，行为对象自身只持有固定引用。
class _ToolbarProbe {
  List<ContextMenuButtonItem>? items;
  int builds = 0;
}

/// 通过公开的 [ElSelectionBehavior] 注入观测附属层：
///
/// - 句柄沿用平台默认外观与几何，只在外面包一层 [probeHandleKey]；
/// - 工具条 / 右键菜单记录宿主给出的动作项，渲染为一个 [probeToolbarKey] 色块；
/// - 放大镜立即显示，记录每次构建拿到的 [MagnifierInfo]。
class SelectionProbeControls extends ElSelectionBehavior {
  /// 创建观测外观。
  SelectionProbeControls();

  /// 最近一次工具条 / 菜单构建拿到的动作项。
  List<ContextMenuButtonItem>? get toolbarItems => _toolbar.items;
  set toolbarItems(List<ContextMenuButtonItem>? value) => _toolbar.items = value;

  /// 工具条 / 菜单构建次数。
  int get toolbarBuilds => _toolbar.builds;

  final _toolbar = _ToolbarProbe();

  /// 每次放大镜构建拿到的几何，按时间顺序。
  final List<MagnifierInfo> magnifierInfos = [];

  /// 按类型执行最近一次菜单里的动作，返回是否找到并执行。
  bool invoke(ContextMenuButtonType type) {
    final item = toolbarItems?.where((item) => item.type == type).firstOrNull;
    final pressed = item?.onPressed;
    if (pressed == null) return false;
    pressed();
    return true;
  }

  @override
  Duration get magnifierDuration => Duration.zero;

  @override
  ElSelectionHandle? buildHandle(BuildContext context, TextSelectionHandleType type, double lineHeight, Color color) {
    final handle = (const TestSelectionBehavior()).buildHandle(context, type, lineHeight, color);
    return (
      child: KeyedSubtree(key: probeHandleKey(type), child: handle.child),
      size: handle.size,
      anchor: handle.anchor,
      hitRect: handle.hitRect,
    );
  }

  @override
  ElSelectionMagnifier? buildMagnifier(BuildContext context, MagnifierInfo info, {required double animationValue}) {
    magnifierInfos.add(info);
    final center = info.globalGesturePosition - const Offset(0, 60);
    return (child: const SizedBox(width: 40, height: 24), rect: Rect.fromCenter(center: center, width: 40, height: 24));
  }

  @override
  Widget? buildToolbar(BuildContext context, List<ContextMenuButtonItem> items, {required bool isAbove}) {
    toolbarItems = items;
    _toolbar.builds++;
    return const SizedBox(key: probeToolbarKey, width: 120, height: 32);
  }

  @override
  Widget? buildContextMenu(BuildContext context, List<ContextMenuButtonItem> items, {required bool isAbove}) =>
      buildToolbar(context, items, isAbove: isAbove);
}

/// 把 [controls] 作为附属层外观注入到 [child]。
Widget withSelectionProbe(ElSelectionBehavior? controls, Widget child) =>
    ElSelectionConfiguration(behavior: controls ?? const TestSelectionBehavior(), child: child);

/// 测试通过统一行为覆写交互参数，同时保留当前宿主注入的控件外观。
Widget withSelectionInteraction(ElSelectionBehavior? interaction, Widget child) => interaction == null
    ? child
    : Builder(
        builder: (context) => ElSelectionConfiguration(
          behavior: ElSelectionConfiguration.of(context).copyWith(
            verticalAutoScrollBeltExtent: interaction.verticalAutoScrollBeltExtent,
            horizontalAutoScrollBeltExtent: interaction.horizontalAutoScrollBeltExtent,
            dragThreshold: interaction.dragThreshold,
            longPressDelay: interaction.longPressDelay,
            longPressSelection: interaction.longPressSelection,
            longPressAutoScrollThreshold: interaction.longPressAutoScrollThreshold,
            clearOnTapOutside: interaction.clearOnTapOutside,
            clearOnEsc: interaction.clearOnEsc,
            showHandles: interaction.showHandles,
            showMagnifier: interaction.showMagnifier,
            showToolbar: interaction.showToolbar,
            longPressHaptics: interaction.longPressHaptics,
            handleHaptics: interaction.handleHaptics,
            touchAutoScroll: interaction.touchAutoScroll,
            mouseAutoScroll: interaction.mouseAutoScroll,
            hideHandlesWhileScrolling: interaction.hideHandlesWhileScrolling,
            hideDraggedHandle: interaction.hideDraggedHandle,
            hideHandleBehindMagnifier: interaction.hideHandleBehindMagnifier,
          ),
          child: child,
        ),
      );
