import 'package:android_ui/src/core.dart';
import 'package:flutter/rendering.dart' show RenderCustomPaint;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder title(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Finder painter() => find
      .descendant(
        of: find.byType(GroupBox),
        matching: find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter != null),
      )
      .first;

  testWidgets('主色标题、16/16/16/8 留白和 20 行高，底线全宽且不占布局高度', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 260,
          child: GroupBox(title: '基本信息', child: SizedBox(height: 50)),
        ),
      ),
    );
    final header = tester.widget<Div>(title('基本信息'));
    final vars = Div.of(tester.element(title('基本信息')));
    expect(
      (header.style!.fontSize, header.style!.lineHeight, header.style!.fontWeight),
      (14, 20 / 14, FontWeight.w500),
    );
    expect(header.style!.letterSpacing, .1);
    expect(header.style!.padding, EdgeInsets.fromLTRB(16, 16, 16, 8));
    expect(header.style!.color, vars.primary);
    expect(tester.getSize(find.byType(GroupBox)), Size(260, 94));
    expect(
      tester.renderObject<RenderCustomPaint>(painter()),
      paints..rect(rect: Rect.fromLTWH(0, 93, 260, 1), color: vars.currentColor.withValues(alpha: .12)),
    );
  });

  testWidgets('共享主题和实例按字段合并，明暗切换/隐藏标题保留正文编辑状态与焦点', (tester) async {
    final input = GlobalKey<InputState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final model = ValueNotifier('原值');
    addTearDown(model.dispose);
    Widget scene(bool dark, Object? heading) => AndroidTestHost.build(
      Div(
        style: .new(
          vars: {Tokens.groupBox: GroupBoxThemeData(titleStyle: .new(fontSize: 18), dividerColor: Color(0xff123456))},
        ),
        child: SizedBox(
          width: 260,
          child: GroupBox(
            title: heading,
            style: .new(
              vars: {
                Tokens.groupBox: GroupBoxThemeData(
                  titleStyle: .new(fontWeight: .w700, padding: .all(10)),
                ),
              },
            ),
            child: Input(key: input, focusNode: focus, modelValue: model),
          ),
        ),
      ),
      brightness: dark ? .dark : .light,
    );
    await tester.pumpWidget(scene(false, '设置'));
    final state = input.currentState;
    focus.requestFocus();
    state!.insertText('编辑');
    await tester.pumpAndSettle();
    final header = tester.widget<Div>(title('设置'));
    expect(
      (header.style!.fontSize, header.style!.fontWeight, header.style!.padding),
      (18, FontWeight.w700, EdgeInsets.all(10)),
    );
    expect(tester.renderObject<RenderCustomPaint>(painter()), paints..rect(color: .new(0xff123456)));
    await tester.pumpWidget(scene(true, null));
    expect(input.currentState, same(state));
    expect(state.text, '原值编辑');
    expect(focus.hasPrimaryFocus, true);
    expect(title('设置'), findsNothing);
    expect(tester.getSize(find.byType(GroupBox)).height, 44);
  });

  testWidgets('窄屏 RTL 与双倍字号标题可换行，正文仍可编辑且无外框裁剪', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 240,
            child: GroupBox(
              title: '多语言标题与账户资料',
              child: Input(value: 'Test'),
            ),
          ),
        ),
        brightness: .dark,
        direction: .rtl,
      ),
    );
    expect(tester.getSize(find.byType(GroupBox)).width, 240);
    expect(tester.getSize(title('多语言标题与账户资料')).height, greaterThan(44));
    expect(tester.takeException(), isNull);
  });
}
