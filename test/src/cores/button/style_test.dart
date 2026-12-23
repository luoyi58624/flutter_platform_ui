import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _Plain extends ElComponents {
  const _Plain();

  @override
  ElButtonStyle Function(BuildContext, ElButton) get buttonStyleBuilder =>
      (_, _) => const ElButtonStyle(
        spacing: 9,
        style: ElStyle(minHeight: 32, minWidth: 64, fontSize: 13, fontWeight: .w600, iconSize: 19),
      );
}

void main() {
  testWidgets('预设未声明状态外观时，内核不补充透明度或禁用光标', (tester) async {
    const disabled = ElStyle(color: Color(0xff808080));
    await tester.pumpWidget(
      buttons(
        const Column(
          children: [
            ElButton(loading: true, child: '加载'),
            ElButton(
              disabled: true,
              style: ElButtonStyle(style: ElStyle(onDisabled: disabled)),
              child: '禁用',
            ),
          ],
        ),
        components: const _Plain(),
      ),
    );
    final faces = tester.widgetList<ElView>(buttonSurface);
    final style = faces.first.style!;
    expect(style.fontSize, 13);
    expect(style.fontWeight, FontWeight.w600);
    expect(tester.widget<Row>(find.byType(Row).first).spacing, 9);
    expect(tester.getSize(find.byType(ElProgressView)), const Size.square(19));
    expect(style.opacity, isNull);
    expect(style.onDisabled, isNull);
    expect(faces.last.style!.onDisabled, disabled);
  });
}
