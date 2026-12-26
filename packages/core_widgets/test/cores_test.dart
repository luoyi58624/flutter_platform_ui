import 'package:core_widgets/cores.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';

class _NoFeedback extends Components {
  const _NoFeedback();

  @override
  SelectionMenuBuilder? get contextMenuBuilder => null;
  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => null;
  @override
  SelectionHandleStyle? get selectionHandleStyle => null;
  @override
  MagnifierStyle? get magnifierStyle => null;
}

void main() {
  testWidgets('Components 默认提供平台滚动和选区反馈', (tester) async {
    const components = Components();
    expect(components.scrollbarBuilder, isNotNull);
    expect(components.refresherBuilder, isNotNull);
    expect(components.contextMenuBuilder, SelectionMenus.contextMenu);
    expect(components.floatingToolbarBuilder, SelectionMenus.toolbar);
    switch (defaultTargetPlatform) {
      case .android || .fuchsia:
        expect(components.selectionHandleStyle, same(const SelectionHandleStyle.android()));
        expect(components.magnifierStyle, same(const MagnifierStyle.android()));
      case .iOS:
        expect(components.selectionHandleStyle, same(const SelectionHandleStyle.ios()));
        expect(components.magnifierStyle, same(const MagnifierStyle.ios()));
      case .windows || .macOS || .linux:
        expect(components.selectionHandleStyle, isNull);
        expect(components.magnifierStyle, isNull);
    }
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
            child: enabled ? body : ComponentProvider(components: const _NoFeedback(), child: body),
          ),
        ),
      );
      final gesture = await tester.startGesture(tester.getTopLeft(find.byType(DocsSelection)) + const Offset(130, 10));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), enabled ? findsOneWidget : findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.text, 'world');
      expect(find.byType(RawMagnifier), findsNothing);
      expect(find.byKey(const ValueKey('selection-handle-visual')), enabled ? findsNWidgets(2) : findsNothing);
      final toolbar = find.byType(FloatingToolbar);
      expect(toolbar, enabled ? findsOneWidget : findsNothing);
      if (enabled) {
        final items = tester.widget<FloatingToolbar>(toolbar).items;
        expect(items.map((item) => item.title), ['Copy', 'Select all']);
        expect(items.every((item) => item.shortcut == null && !item.disabled), isTrue);
      }
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('独立控件尊重最近预设的 null，显式样式仍优先', (tester) async {
    await tester.pumpWidget(
      const ComponentProvider(
        components: _NoFeedback(),
        child: Row(
          textDirection: .ltr,
          children: [
            SelectionHandle(),
            Magnifier(),
            SelectionHandle(style: SelectionHandleStyle.android()),
            Magnifier(style: MagnifierStyle.android()),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(SelectionHandle).first), Size.zero);
    expect(tester.getSize(find.byType(Magnifier).first), Size.zero);
    expect(tester.getSize(find.byType(SelectionHandle).last).width, 22);
    expect(tester.getSize(find.byType(Magnifier).last), const MagnifierStyle.android().size);
  }, variant: TargetPlatformVariant.only(.android));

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
