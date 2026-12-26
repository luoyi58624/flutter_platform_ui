import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/el_test_app.dart';

void main() {
  for (final twoAxis in [false, true]) {
    final name = twoAxis ? 'TwoAxisScroll' : 'Scroll';

    testWidgets('$name 的 viewportDecorator 可直接组合普通文本并保留语义', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final vertical = ScrollController();
        addTearDown(() async {
          await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
          vertical.dispose();
        });

        const footerKey = ValueKey('decorator-footer');
        Widget decorate(BuildContext context, Widget viewport) => Column(
          children: [
            Expanded(child: viewport),
            const Text('固定装饰', key: footerKey),
          ],
        );

        final slivers = [
          SliverFixedExtentList(
            itemExtent: 32,
            delegate: SliverChildBuilderDelegate(
              (context, index) => Text('正文 $index', key: ValueKey('body-$index')),
              childCount: 40,
            ),
          ),
        ];
        final scroll = twoAxis
            ? TwoAxisScroll.sliver(
                verticalController: vertical,
                scrollbars: false,
                contentWidth: (width) => width + 160,
                viewportDecorator: decorate,
                slivers: slivers,
              )
            : Scroll.sliver(controller: vertical, viewportDecorator: decorate, slivers: slivers);

        await tester.pumpWidget(
          ElTestApp(
            scrollBehavior: const ScrollBehavior().copyWith(scrollbars: false),
            home: Div(
              style: Style(alignment: Alignment.topLeft),
              child: Div(style: Style(width: 320, height: 200), child: scroll),
            ),
          ),
        );
        await tester.pump();

        // 装饰使用普通 Column/Text，不在测试端补语义标记。
        expect(tester.takeException(), isNull);
        expect(vertical.position.maxScrollExtent, greaterThan(64));
        expect(tester.getSemantics(find.byKey(const ValueKey('body-0'))).getSemanticsData().label, contains('正文 0'));
        expect(tester.getSemantics(find.byKey(footerKey)).getSemanticsData().label, contains('固定装饰'));
        final footerBefore = tester.getRect(find.byKey(footerKey));

        vertical.jumpTo(64);
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(vertical.offset, closeTo(64, 0.01));
        expect(tester.getRect(find.byKey(footerKey)), footerBefore);
        // 每次重新读取当前语义节点，避免持有上一次构建的旧节点。
        expect(tester.getSemantics(find.byKey(const ValueKey('body-2'))).getSemanticsData().label, contains('正文 2'));
        expect(tester.getSemantics(find.byKey(footerKey)).getSemanticsData().label, contains('固定装饰'));
      } finally {
        semantics.dispose();
      }
    });
  }
}
