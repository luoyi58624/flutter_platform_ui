import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  tearDown(() {
    Material2Ui.uninstall();
    SelectionGlobalConfig.reset();
  });

  test('导入不注册；安装保留已有实现，重复调用不覆盖显式关闭的菜单', () {
    expect(SelectionGlobalConfig.contextMenuBuilder, isNull);
    Widget custom(BuildContext context, SelectionMenuState state) => Div();
    SelectionGlobalConfig.contextMenuBuilder = custom;
    Material2Ui.install();
    expect(SelectionGlobalConfig.contextMenuBuilder, same(custom));
    expect(SelectionGlobalConfig.floatingToolbarBuilder, isNotNull);
    expect(SelectionGlobalConfig.handleStyleResolver, isNotNull);
    expect(SelectionGlobalConfig.magnifierStyleResolver, isNotNull);
    SelectionGlobalConfig.floatingToolbarBuilder = null;
    Material2Ui.install();
    expect(SelectionGlobalConfig.floatingToolbarBuilder, isNull);
    Material2Ui.uninstall();
    expect(SelectionGlobalConfig.contextMenuBuilder, same(custom));
    expect(SelectionGlobalConfig.handleStyleResolver, isNull);
  });

  testWidgets('成品入口提供输入框预设，局部样式和多行配置直接送到底层', (tester) async {
    const local = Style(padding: EdgeInsets.all(7));
    const field = Input.textarea(viewStyle: local, rows: 4);
    expect(const Input().viewStyle?.border, isNotNull);
    expect(field.viewStyle, same(local));
    expect(field.maxLine, 4);
    expect(field.minLine, 4);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff000000),
        builder: (_, _) => const Material2Root(
          child: Center(child: SizedBox(width: 180, child: field)),
        ),
      ),
    );
    expect(tester.state(find.byWidget(field)), isA<InputState>());
  });
}
