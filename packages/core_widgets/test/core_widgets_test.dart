import 'package:core_widgets/core_widgets.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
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

  testWidgets('只安装右键回调，自定义任意 Widget；旧面板不能控制新一轮选区', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const panel = SizedBox(key: ValueKey('custom'), width: 92, height: 30);
    const body = Text('core selection');
    late SelectionMenuState active;
    SelectionGlobalConfig.contextMenuBuilder = (context, state) {
      active = state;
      return const Center(child: panel);
    };

    Future<void> mount({required bool enabled}) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          builder: (_, _) => Overlay.wrap(
            child: Center(
              child: DocsSelection(controller: controller, contextMenuEnabled: enabled, child: body),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.selectAll();
      await tester.pumpAndSettle();
    }

    Future<Offset> open() async {
      final point = tester.getCenter(find.byWidget(body));
      await tester.tapAt(point, buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      return point;
    }

    await mount(enabled: false);
    await open();
    expect(find.byWidget(panel), findsNothing);
    await mount(enabled: true);
    final position = await open();
    expect(find.byWidget(panel), findsOneWidget);
    final first = active;
    expect(first.type, SelectionMenuType.contextMenu);
    expect(first.geometry.value.anchor.topLeft, position);
    expect(first.canCopy, isTrue);
    expect(first.hasSelection, isTrue);
    expect(first.selectedText, 'core selection');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(first.isActive, isFalse);
    expect(find.byWidget(panel), findsNothing);
    expect(controller.text, 'core selection');

    await open();
    expect(active, isNot(same(first)));
    first.clearSelection();
    first.close();
    await tester.pumpAndSettle();
    expect(active.isActive, isTrue);
    expect(controller.text, 'core selection');
    active.close();
    await tester.pumpAndSettle();
    expect(find.byWidget(panel), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
