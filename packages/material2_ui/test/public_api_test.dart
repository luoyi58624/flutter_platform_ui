import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  testWidgets('只注入 M2Components：输入法写入城市，按钮提交当前值，空值和加载中不提交', (tester) async {
    var city = '';
    var saving = false;
    final submissions = <String>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff6200ee),
        builder: (_, _) => ComponentProvider(
          components: const M2Components(),
          child: Center(
            child: SizedBox(
              width: 280,
              child: StatefulBuilder(
                builder: (_, update) => Column(
                  mainAxisSize: .min,
                  children: [
                    M2Input(placeholder: '城市', onChanged: (value) => update(() => city = value)),
                    M2Button(
                      type: .primary,
                      disabled: city.isEmpty,
                      loading: saving,
                      onTap: (_) {
                        submissions.add(city);
                        update(() => saving = true);
                      },
                      child: '保存',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final input = find.byType(M2Input);
    final submit = find.byType(M2Button);
    expect(ComponentProvider.of(tester.element(input)), same(const M2Components()));
    await tester.tapAt(tester.getCenter(submit));
    await tester.pump();
    expect(submissions, isEmpty);

    await tester.tap(input);
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('杭州');
    await tester.pump();
    expect(city, '杭州');
    await tester.tap(submit);
    await tester.pump();
    expect(submissions, ['杭州']);
    expect(tester.widget<M2Button>(submit).loading, isTrue);

    // 圆环会一直转，只推进一小段时间后再次点击实际按钮位置。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(tester.getCenter(submit));
    await tester.pump();
    expect(submissions, ['杭州']);
  });
}
