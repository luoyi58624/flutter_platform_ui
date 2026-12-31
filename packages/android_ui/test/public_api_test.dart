import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  testWidgets('只注入 AndroidComponents：输入法写入城市，按钮提交当前值，空值和加载中不提交', (tester) async {
    var city = '';
    var saving = false;
    final submissions = <String>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff6200ee),
        builder: (_, _) => ComponentProvider(
          components: const AndroidComponents(),
          child: Center(
            child: SizedBox(
              width: 280,
              child: StatefulBuilder(
                builder: (_, update) => Column(
                  mainAxisSize: .min,
                  children: [
                    AndroidInput(placeholder: '城市', onChanged: (value) => update(() => city = value)),
                    AndroidButton(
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

    final input = find.byType(AndroidInput);
    final submit = find.byType(AndroidButton);
    expect(ComponentProvider.of(tester.element(input)), same(const AndroidComponents()));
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
    expect(tester.widget<AndroidButton>(submit).loading, isTrue);

    // 圆环会一直转，只推进一小段时间后再次点击实际按钮位置。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(tester.getCenter(submit));
    await tester.pump();
    expect(submissions, ['杭州']);
  });
}
