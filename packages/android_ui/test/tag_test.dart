import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Finder surface() => find.byWidgetPredicate((w) => w is Div && w.style?.height == 32 && w.style?.fontSize == 14);
  final waves = find.byWidgetPredicate(
    (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
  );

  testWidgets('卡面之外的 48 热区仍可选择，取消按压不切值，局部暗色外观优先', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        Tag.toggle(
          modelValue: model,
          label: '热区',
          style: Style(
            bgColor: Color(0xffaabbcc),
            onDark: Style(bgColor: Color(0xff102030), color: Color(0xffffffff)),
          ),
        ),
        brightness: .dark,
      ),
    );
    final rect = tester.getRect(find.byType(Tag));
    expect(rect.height, 48);
    expect(tester.getRect(surface()).height, 32);
    expect(tester.widget<Div>(surface()).style!.bgColor, Color(0xff102030));
    final press = await tester.startGesture(rect.topCenter + Offset(0, 1));
    await tester.pump();
    expect(waves, findsOneWidget);
    await press.cancel();
    await tester.pumpAndSettle();
    expect(model.value, isFalse);
    expect(waves, findsNothing);
    await tester.tapAt(rect.bottomCenter - Offset(0, 1));
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
  });

  testWidgets('RTL 下双倍字号保留单行文字的上下留白，删除操作不会随长标签挤出热区', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 140,
            child: Tag(
              label: '只显示本周已完成的任务',
              closable: true,
              onClose: () => closed++,
              style: .new(vars: {Tokens.tag: AndroidTagThemeData(closeSemanticLabel: '清除筛选条件')}),
            ),
          ),
        ),
        direction: .rtl,
      ),
    );
    final tag = tester.getRect(find.byType(Tag));
    expect(tag.height, closeTo(52, .01));
    final close = find.byElementPredicate(
      (e) => e is DivElement && e.renderObject.semantics?.properties.label == '清除筛选条件',
    );
    expect(tester.getRect(close).left, greaterThanOrEqualTo(tag.left));
    expect(tester.getRect(close).right, lessThanOrEqualTo(tag.right));
    expect(tester.getCenter(close).dx, lessThan(tag.center.dx));
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(closed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('四种静态卡面保持 32 高，无动作不显示波纹，明暗与局部样式可覆盖', (tester) async {
    for (final mode in Brightness.values) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Wrap(
            spacing: 8,
            children: [
              for (final variant in ComponentVariant.values)
                Tag(
                  label: variant.name,
                  style: .new(vars: {Tokens.tag: AndroidTagThemeData(variant: variant)}),
                ),
            ],
          ),
          brightness: mode,
        ),
      );
      final panels = tester.widgetList<Div>(surface()).toList();
      expect(panels, hasLength(4));
      expect(panels[0].style!.bgColor, isNotNull);
      expect(panels[1].style!.bgColor, isNotNull);
      expect(panels[2].style!.border, isNotNull);
      expect(panels[3].style!.bgColor, isNull);
      expect(tester.getSize(find.byType(Tag).first).height, 32);
      final press = await tester.startGesture(tester.getCenter(find.byType(Tag).first));
      await tester.pump();
      expect(waves, findsNothing);
      await press.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('筛选组遵守业务值和数量上限，选中勾选改变宽度时波纹仍铺满卡面', (tester) async {
    final model = ValueNotifier<List<String>>([]);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        TagGroup<String>(
          modelValue: model,
          max: 1,
          child: Wrap(
            spacing: 8,
            children: [
              Tag(label: '湖泊', value: 'lake'),
              Tag(label: '海岛', value: 'sea'),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(Tag).first).height, 48);
    final press = await tester.startGesture(tester.getCenter(label('湖泊')));
    await tester.pump();
    await tester.pump(Duration(milliseconds: 250));
    expect(waves, findsOneWidget);
    await press.up();
    await tester.pump();
    expect(model.value, ['lake']);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Icons.check), findsOneWidget);
    final card = tester.getRect(surface().first);
    expect((tester.getCenter(waves) - card.center).distance, lessThan(1));
    final paintedWidth = (tester.getBottomRight(waves) - tester.getTopLeft(waves)).dx;
    expect(paintedWidth, closeTo((card.bottomRight - card.topLeft).distance, 1));
    await tester.pumpAndSettle();
    await tester.tap(label('海岛'), warnIfMissed: false);
    expect(model.value, ['lake']);
    await tester.tap(label('湖泊'));
    await tester.pumpAndSettle();
    expect(model.value, isEmpty);
  });

  testWidgets('删除按钮只产生自身波纹、不激活主体；数量下限不妨碍主体操作，恢复按原顺序', (tester) async {
    final visible = ValueNotifier<List<String>>(['杭州', '上海']);
    addTearDown(visible.dispose);
    var presses = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        TagGroup<String>.closable(
          modelValue: visible,
          min: 1,
          children: [
            for (final city in ['杭州', '上海']) Tag(label: city, onPressed: () => presses++),
          ],
        ),
      ),
    );
    Finder close() => find.byElementPredicate(
      (e) =>
          e is DivElement &&
          e.renderObject.semantics?.properties.button == true &&
          e.renderObject.semantics?.properties.label?.startsWith('移除标签 ') == true,
    );
    final press = await tester.startGesture(tester.getCenter(close().first));
    await tester.pump();
    expect(waves, findsOneWidget);
    await press.up();
    await tester.pumpAndSettle();
    expect(visible.value, ['上海']);
    expect(presses, 0);
    await tester.tapAt(tester.getCenter(close()));
    await tester.pumpAndSettle();
    expect(presses, 0);
    await tester.tap(label('上海'));
    await tester.pumpAndSettle();
    expect(presses, 1);
    visible.value = ['上海', '杭州'];
    await tester.pumpAndSettle();
    expect(tester.widget<Tag>(find.byType(Tag).first).label, '杭州');
  });

  testWidgets('独立布尔模式支持表单、键盘和默认动作取消，RTL 主题保留删除语义', (tester) async {
    final data = <String, dynamic>{'saved': false};
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var prevent = true;
    await tester.pumpWidget(
      AndroidTestHost.build(
        Form(
          model: data,
          child: FormItem(
            prop: 'saved',
            child: Tag.toggle(
              label: '收藏',
              focusNode: focus,
              closable: true,
              style: .new(vars: {Tokens.tag: AndroidTagThemeData(closeSemanticLabel: '删除收藏')}),
              onPressed: () {},
              event: Event(
                onTap: (event) {
                  if (prevent) event.preventDefault();
                },
              ),
            ),
          ),
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    await tester.tap(label('收藏'));
    await tester.pumpAndSettle();
    expect(data['saved'], isFalse);
    prevent = false;
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(data['saved'], isTrue);
    expect(find.semantics.byPredicate((node) => node.label == '删除收藏'), findsOne);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pumpAndSettle();
    expect(data['saved'], isFalse);
  });
}
