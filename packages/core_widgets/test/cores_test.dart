import 'package:core_widgets/cores.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('核心滚动预设只启用滚动条和刷新器，不注入选区反馈', () {
    const components = ScrollComponents();
    expect(components.scrollbarBuilder, isNotNull);
    expect(components.refresherBuilder, isNotNull);
    expect(components.contextMenuBuilder, isNull);
    expect(components.floatingToolbarBuilder, isNull);
    expect(components.selectionHandleStyle, isNull);
    expect(components.magnifierStyle, isNull);
  });

  testWidgets('内核不安装品牌组件也能布局、全选和清空文档', (tester) async {
    const components = Components();
    expect(components.contextMenuBuilder, isNull);
    expect(components.floatingToolbarBuilder, isNull);
    expect(components.selectionHandleStyle, isNull);
    expect(components.magnifierStyle, isNull);
    expect(components.scrollbarBuilder, isNull);
    expect(components.refresherBuilder, isNull);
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
    expect(ComponentProvider.of(context), same(components));
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'core');
    controller.clear();
    expect(controller.text, isNull);
  });
}
