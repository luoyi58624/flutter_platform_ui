import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final buttonSurface = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
  Widget buttons(Widget child) => Directionality(textDirection: .ltr, child: child);

  testWidgets('无品牌时不指定按钮的尺寸、颜色、圆角或禁用外观', (tester) async {
    await tester.pumpWidget(
      buttons(const Center(child: Button(disabled: true, child: SizedBox(width: 23, height: 12)))),
    );
    expect(tester.getSize(buttonSurface), const Size(23, 12));
    final button = tester.renderObject<RenderDiv>(buttonSurface);
    expect(tester.widget<Button>(find.byType(Button)).style, isNull);
    final style = button.committedResolvedStyle.box;
    expect(style.padding, isNull);
    expect(style.bgColor, isNull);
    expect(style.border, isNull);
    expect(style.borderRadius, isNull);
    expect(button.semantics!.properties.enabled, isFalse);
  });

  testWidgets('空样式或仅指定文字颜色都不会带入默认外观和按下反馈', (tester) async {
    for (final style in const <Style>[.new(), .new(color: .new(0xff18642c))]) {
      await tester.pumpWidget(
        buttons(
          Center(
            child: Button(style: style, onTap: (_) {}, child: const SizedBox(width: 23, height: 12)),
          ),
        ),
      );
      final button = tester.renderObject<RenderDiv>(buttonSurface);
      expect(tester.getSize(buttonSurface), const Size(23, 12));
      expect(button.committedResolvedStyle.box.padding, isNull);
      expect(button.committedResolvedStyle.box.borderRadius, isNull);
      expect(button.committedResolvedStyle.box.bgColor, isNull);
      if (style.color != null) expect(button.committedResolvedStyle.textStyle.color, style.color);
      final press = await tester.startGesture(tester.getCenter(buttonSurface));
      await tester.pump();
      expect(button.committedResolvedStyle.box.bgColor, isNull);
      await press.up();
    }
  });

  testWidgets('按钮内边距可点，外层 Center 留白不响应点击', (tester) async {
    var presses = 0;
    final frame = UniqueKey();
    await tester.pumpWidget(
      buttons(
        Center(
          child: SizedBox(
            key: frame,
            width: 120,
            height: 60,
            child: Padding(
              padding: EdgeInsets.all(8),
              child: Center(
                child: Button(
                  style: const .new(padding: .symmetric(horizontal: 14, vertical: 10)),
                  onTap: (_) => presses++,
                  child: const SizedBox(width: 32, height: 16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final center = tester.getCenter(find.byKey(frame));
    expect(tester.getCenter(buttonSurface), center);
    expect(tester.getSize(buttonSurface), const Size(60, 36));
    await tester.tapAt(center + const Offset(36, 0));
    expect(presses, 0);
    await tester.tapAt(center + const Offset(24, 0));
    expect(presses, 1);
    await tester.tapAt(center);
    expect(presses, 2);
  });

  testWidgets('块级按钮直接遵守父级紧约束，整个按钮都响应点击', (tester) async {
    var presses = 0;
    await tester.pumpWidget(
      buttons(
        Center(
          child: SizedBox(
            width: 120,
            height: 60,
            child: Button(block: true, onTap: (_) => presses++, child: '执行'),
          ),
        ),
      ),
    );
    expect(tester.renderObject(buttonSurface), isA<RenderDiv>());
    expect(tester.getSize(buttonSurface), Size(120, 60));
    await tester.tapAt(tester.getTopLeft(buttonSurface) + Offset(5, 5));
    expect(presses, 1);
  });

  testWidgets('文字和禁用外观使用调用方样式', (tester) async {
    const disabled = Style(color: Color(0xff808080));
    await tester.pumpWidget(
      buttons(
        Column(
          children: [
            Button(
              style: Style(fontSize: 13, fontWeight: .w600),
              child: '执行',
            ),
            Button(
              disabled: true,
              style: Style(onDisabled: disabled),
              child: '禁用',
            ),
          ],
        ),
      ),
    );
    final faces = tester.widgetList<Div>(buttonSurface);
    final style = faces.first.style!;
    expect(style.fontSize, 13);
    expect(style.fontWeight, FontWeight.w600);
    expect(style.opacity, isNull);
    expect(style.onDisabled, isNull);
    expect(faces.last.style!.onDisabled, disabled);
  });

  testWidgets('自定义尺寸和圆角，块级按钮占满可用宽度', (tester) async {
    final radius = BorderRadius.circular(12);
    await tester.pumpWidget(
      buttons(
        Column(
          children: [
            Button(
              style: Style(width: 40, height: 24, borderRadius: radius),
              child: '小',
            ),
            Button(
              block: true,
              style: Style(width: '100%', minHeight: 48),
              child: '提交',
            ),
            Button(
              block: true,
              style: Style(width: '100%'),
              child: SizedBox(width: 24, height: 20),
            ),
            Button(block: true, style: Style(width: 80), child: '指定宽度'),
          ],
        ),
      ),
    );

    final style = tester.widget<Div>(buttonSurface.first).style!;
    expect(style.borderRadius, radius);
    expect(tester.getSize(buttonSurface.first), Size(40, 24));
    final width = tester.getSize(find.byType(Column)).width;
    expect(tester.getSize(buttonSurface.at(1)), Size(width, 48));
    expect(tester.getSize(buttonSurface.at(2)), Size(width, 20));
    expect(tester.getSize(buttonSurface.last).width, 80);
  });
}
