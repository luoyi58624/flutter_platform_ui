import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final tags = find.byType(Tag);
  Widget host(Widget child) => ElTestApp(home: Center(child: child));

  testWidgets('自定义外观保留分组门禁、关闭按钮隔离和原始事件取消', (tester) async {
    final model = ValueNotifier<List<String>>(['甲']);
    addTearDown(model.dispose);
    var presses = 0;
    var prevent = true;
    await tester.pumpWidget(
      host(
        TagGroup<String>(
          modelValue: model,
          child: Tag(
            label: '甲',
            closable: true,
            onPressed: () => presses++,
            event: Event(
              onTap: (event) {
                if (prevent) event.preventDefault();
              },
            ),
            builder: (context, state) => state.buildItem(
              context,
              style: Style(minHeight: 48),
              child: Row(
                mainAxisSize: .min,
                children: [
                  Div(child: '内容'),
                  state.buildCloseButton(child: '关', style: Style(width: 32, height: 32), semanticLabel: '删除'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byWidgetPredicate((w) => w is Div && w.child == '内容'));
    expect(model.value, ['甲']);
    expect(presses, 0);
    prevent = false;
    await tester.tap(find.byWidgetPredicate((w) => w is Div && w.child == '内容'));
    await tester.pump();
    expect(model.value, isEmpty);
    expect(presses, 1);
    final close = find.byType(Button);
    final pointer = await tester.startGesture(tester.getCenter(close));
    await tester.pump();
    await pointer.up();
    await tester.pump();
    expect(presses, 1);
    expect(find.bySemanticsLabel('删除'), findsOneWidget);
  });

  testWidgets('独立切换可取消默认动作，键盘激活先选中再通知', (tester) async {
    final focus = FocusNode();
    final model = ValueNotifier(false);
    addTearDown(focus.dispose);
    addTearDown(model.dispose);
    final presses = <bool>[];
    var prevent = true;
    await tester.pumpWidget(
      host(
        Tag.toggle(
          label: '收藏',
          focusNode: focus,
          modelValue: model,
          event: Event(
            onTap: (event) {
              if (prevent) event.preventDefault();
            },
          ),
          onPressed: () => presses.add(model.value),
        ),
      ),
    );
    await tester.tap(tags);
    expect(presses, isEmpty);
    prevent = false;
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(presses, [true, false]);
  });

  testWidgets('筛选组按业务值写回并限制数量，独立标签不参与分组', (tester) async {
    final model = ValueNotifier<List<int>>([1]);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        TagGroup<int>(
          modelValue: model,
          min: 1,
          max: 2,
          child: const Wrap(
            children: [
              Tag(label: '甲', value: 1),
              Tag(label: '乙', value: 2),
              Tag(label: '丙', value: 3),
              Tag.toggle(label: '独立'),
            ],
          ),
        ),
      ),
    );
    expect(tester.state<TagState>(tags.first).disabled, isTrue);
    await tester.tap(tags.at(1));
    await tester.pump();
    expect(model.value, [1, 2]);
    expect(tester.state<TagState>(tags.at(2)).disabled, isTrue);
    await tester.tap(tags.last);
    await tester.pump();
    expect(tester.state<TagState>(tags.last).selected, isTrue);
    expect(model.value, [1, 2]);
    await tester.tap(tags.first);
    await tester.pump();
    expect(model.value, [2]);
  });

  testWidgets('关闭操作不触发主体，保留最后一项时关闭按钮不能误触主体，恢复按原顺序', (tester) async {
    final visible = ValueNotifier<List<String>>(['甲', '乙']);
    addTearDown(visible.dispose);
    final actions = <String>[];
    await tester.pumpWidget(
      host(
        TagGroup<String>.closable(
          modelValue: visible,
          min: 1,
          children: [
            for (final label in ['甲', '乙'])
              Tag(label: label, onPressed: () => actions.add(label), onClose: () => actions.add('关闭$label')),
          ],
        ),
      ),
    );
    final close = find.descendant(of: tags, matching: find.byType(Button));
    await tester.tap(close.first);
    await tester.pumpAndSettle();
    expect(actions, ['关闭甲']);
    expect(visible.value, ['乙']);
    await tester.tapAt(tester.getCenter(close));
    await tester.pump();
    expect(actions, ['关闭甲']);
    await tester.tap(find.byWidgetPredicate((w) => w is Div && w.child == '乙'));
    expect(actions, ['关闭甲', '乙']);
    visible.value = ['乙', '甲'];
    await tester.pump();
    expect(tester.widget<Tag>(tags.first).label, '甲');
  });
}
