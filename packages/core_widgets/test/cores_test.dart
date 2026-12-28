import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

class _NoControlsComponents extends Components {
  const _NoControlsComponents();

  @override
  SelectionStyle get selectionStyle => const _NoControls();
}

class _NoControls extends SelectionStyle {
  const _NoControls();

  @override
  SelectionMenuBuilder? get contextMenuBuilder => null;
  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => null;
  @override
  SelectionHandleBuilder? get handleBuilder => null;
  @override
  SelectionMagnifierBuilder? get magnifierBuilder => null;
}

void main() {
  testWidgets('Components 默认提供平台滚动和选区反馈', (tester) async {
    const components = Components();
    const child = SizedBox.shrink();
    await tester.pumpWidget(child);
    final context = tester.element(find.byWidget(child));
    final android = defaultTargetPlatform == .android || defaultTargetPlatform == .fuchsia;
    final ios = defaultTargetPlatform == .iOS;
    final bar = components.scrollbarBuilder(context);
    expect(bar, android ? isA<AndroidScrollbar>() : (ios ? isA<IosScrollbar>() : isA<DesktopScrollbar>()));
    expect(components.refresherBuilder(context), android ? isA<AndroidRefresher>() : isA<IosRefresher>());
    final style = components.selectionStyle;
    expect(style, same(const SelectionStyle()));
    expect(style.contextMenuBuilder, SelectionMenus.contextMenu);
    expect(style.floatingToolbarBuilder, SelectionMenus.toolbar);
    expect(style.handleBuilder, ios ? buildIosHandle : buildAndroidHandle);
    expect(style.magnifierBuilder, ios ? buildIosMagnifier : buildAndroidMagnifier);
    expect(style.magnifierSize, ios ? const Size(80, 47.5) : const Size(100, 48));
  }, variant: TargetPlatformVariant.all());

  for (final enabled in [true, false]) {
    testWidgets('纯核心长按选词，${enabled ? "默认显示句柄、放大镜和标准工具栏" : "覆写 null 后仍可选词"}', (tester) async {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      final body = Center(
        child: DocsSelection(
          controller: controller,
          child: const Div(
            style: Style(fontFamily: 'Ahem', fontSize: 20, lineHeight: 1),
            child: 'hello world again',
          ),
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Overlay.wrap(
            child: enabled ? body : ComponentProvider(components: const _NoControlsComponents(), child: body),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(DocsSelection));
      final gesture = await tester.startGesture(origin + const Offset(130, 10), kind: PointerDeviceKind.touch);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), enabled ? findsOneWidget : findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.text, 'world');
      expect(find.byType(RawMagnifier), findsNothing);
      final handles = find.byKey(const ValueKey('selection-handle-visual'));
      expect(handles, enabled ? findsNWidgets(2) : findsNothing);
      final toolbar = find.byType(FloatingToolbar);
      expect(toolbar, enabled ? findsOneWidget : findsNothing);
      if (enabled) {
        final items = tester.widget<FloatingToolbar>(toolbar).items;
        expect(items.map((item) => item.title), ['Copy', 'Select all']);
        expect(items.every((item) => item.shortcut == null && !item.disabled), isTrue);
      }

      // 同一个文档切换到鼠标，仍可直接拖选，但不保留触摸浮层。
      final mouse = await tester.startGesture(origin + const Offset(2, 10), kind: PointerDeviceKind.mouse);
      await mouse.moveTo(origin + const Offset(62, 10));
      await tester.pumpAndSettle();
      expect(controller.text, 'hel');
      expect(handles, findsNothing);
      expect(find.byType(RawMagnifier), findsNothing);
      expect(toolbar, findsNothing);
      await mouse.up();
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.windows}));
  }

  testWidgets('内核不安装品牌组件也能布局、全选和清空文档', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DocsSelection(
          controller: controller,
          child: Div(child: 'core'),
        ),
      ),
    );
    await tester.pump();
    final context = tester.element(find.byType(DocsSelection));
    expect(ComponentProvider.maybeOf(context), isNull);
    expect(ComponentProvider.of(context), same(const Components()));
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'core');
    controller.clear();
    expect(controller.text, isNull);
  });
}
