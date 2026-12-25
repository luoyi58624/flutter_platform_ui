import 'package:core_widgets/cores.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(SelectionGlobalConfig.reset);

  testWidgets('内核不安装品牌组件也能布局、全选和清空文档', (tester) async {
    expect(SelectionGlobalConfig.contextMenuBuilder, isNull);
    expect(SelectionGlobalConfig.floatingToolbarBuilder, isNull);
    expect(SelectionGlobalConfig.handleStyleResolver, isNull);
    expect(SelectionGlobalConfig.magnifierStyleResolver, isNull);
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
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'core');
    controller.clear();
    expect(controller.text, isNull);
  });
}
