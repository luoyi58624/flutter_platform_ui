import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/el_test_app.dart';

void main() {
  testWidgets('同帧增删提示栏替换文档时，选区控制器和标题监听切换到新文档', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    final changes = <String?>[];
    controller.addListener(() => changes.add(controller.text));

    // 模拟示例页热重载：标题和控制器保留，正文从直接挂载改为包在提示栏下。
    Widget page({required bool banner}) {
      final article = DocsSelection(controller: controller, child: Text(banner ? '新正文' : '原正文'));
      return ElTestApp(
        home: Column(
          children: [
            ListenableBuilder(listenable: controller, builder: (_, _) => Text(controller.text ?? '未选中')),
            Expanded(
              child: banner
                  ? Column(
                      children: [
                        Text('提示'),
                        Expanded(child: article),
                      ],
                    )
                  : article,
            ),
          ],
        ),
      );
    }

    await tester.pumpWidget(page(banner: false));
    controller.selectAll();
    await tester.pump();
    expect(controller.text, '原正文');

    await tester.pumpWidget(page(banner: true));
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(controller.text, isNull, reason: '替换文档不继承旧选区');
    controller.selectAll();
    await tester.pump();
    expect(controller.text, '新正文', reason: '旧文档销毁不能解绑新文档');
    expect(changes, ['原正文', null, '新正文']);

    controller.clear();
    await tester.pumpWidget(page(banner: false));
    expect(tester.takeException(), isNull);
    controller.selectAll();
    expect(controller.text, '原正文');
  });

  testWidgets('两个同时挂载的文档仍不能共用一个选区控制器', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: Column(
          children: [
            Expanded(
              child: DocsSelection(controller: controller, child: Text('甲')),
            ),
            Expanded(
              child: DocsSelection(controller: controller, child: Text('乙')),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isA<StateError>().having((e) => e.message, 'message', contains('只能绑定一个文档选区')));
  });

  testWidgets('控制器读取可用于监听构建，读取本身不会重复通知', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    var notifications = 0;
    controller.addListener(() => notifications++);
    await tester.pumpWidget(
      ElTestApp(
        home: Column(
          children: [
            DocsSelection(
              controller: controller,
              child: Div(child: 'alpha beta'),
            ),
            ListenableBuilder(listenable: controller, builder: (_, _) => Text(controller.text ?? 'empty')),
          ],
        ),
      ),
    );
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'alpha beta');
    expect(controller.hasSelection, isTrue);
    final before = notifications;
    controller.text;
    controller.text;
    await tester.pump();
    expect(notifications, before, reason: '读取已发布的文字不得额外通知');
    controller.clear();
    await tester.pump();
    expect(controller.text, isNull);
    expect(controller.hasSelection, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('无监听时读取选区后再监听，清空仍通知一次', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: DocsSelection(
          controller: controller,
          child: const Div(child: 'alpha beta'),
        ),
      ),
    );
    controller.selectAll();
    expect(controller.text, 'alpha beta');
    await tester.pump();
    var notifications = 0;
    controller.addListener(() => notifications++);
    controller.clear();
    await tester.pump();
    expect(notifications, 1, reason: '读取不能吞掉后续真实变更通知');
    expect(controller.text, isNull);
    await tester.pump();
    expect(notifications, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('控制器先销毁再卸载文档，不回调已销毁的监听器', (tester) async {
    final controller = SelectionController();
    await tester.pumpWidget(
      ElTestApp(
        home: DocsSelection(
          controller: controller,
          child: Div(child: 'alpha'),
        ),
      ),
    );
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'alpha');
    controller.dispose();
    await tester.pumpWidget(ElTestApp(home: Div(style: Style(width: 0, height: 0))));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
