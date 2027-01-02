import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final tags = find.byType(Tag);
  Widget host(Widget child) => ElTestApp(home: Center(child: child));

  testWidgets('默认标签选中时换色但不跳动，显式样式不混入默认间距', (tester) async {
    await tester.pumpWidget(host(const Tag.toggle(label: '置顶')));
    final box = tester.renderObject<RenderDiv>(tags);
    final color = box.committedResolvedStyle.box.bgColor;
    final size = box.size;
    expect(color, isNotNull);
    await tester.tap(tags);
    await tester.pump();
    expect(box.committedResolvedStyle.box.bgColor, isNot(color));
    expect(box.size, size);
    await tester.pumpWidget(
      host(
        const Tag(
          label: '普通',
          style: .new(color: .new(0xff234567)),
        ),
      ),
    );
    expect(box.committedResolvedStyle.box.bgColor, isNull);
    expect(box.size.width, lessThan(size.width));
  });

  testWidgets('独立标签从关闭回调决定操作，撤销或卸载后旧读屏操作无效', (tester) async {
    var calls = 0;
    final close = find.byKey(const ValueKey(#tagClose));
    await tester.pumpWidget(host(Tag(label: '保存', onClose: () => calls++)));
    final action = tester.widget<Div>(close).semantics!.properties.onTap!;
    action();
    expect(calls, 1);
    await tester.pumpWidget(host(const Tag(label: '保存')));
    expect(close, findsNothing);
    action();
    await tester.pumpWidget(const SizedBox.shrink());
    action();
    expect(calls, 1);
  });

  testWidgets('键盘移除按声明顺序接力、跳过禁用，删除末项回前一项，回调移焦不被抢回', (tester) async {
    final visible = ValueNotifier<List<String>>(['戊', '丁', '丙', '乙', '甲']);
    final editor = FocusNode();
    addTearDown(visible.dispose);
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      host(
        Directionality(
          textDirection: .rtl,
          child: Column(
            mainAxisSize: .min,
            children: [
              TagGroup<String>.closable(
                modelValue: visible,
                children: [
                  const Tag(label: '甲'),
                  const Tag(label: '乙', disabled: true),
                  Tag(label: '丙', onClose: editor.requestFocus),
                  const Tag(label: '丁'),
                  const Tag(label: '戊'),
                ],
              ),
              Focus(focusNode: editor, child: const SizedBox.square(dimension: 30)),
            ],
          ),
        ),
      ),
    );
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    TagState? focused() => FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<TagState>();
    await key(LogicalKeyboardKey.tab);
    expect(focused()?.value, '甲');
    await key(LogicalKeyboardKey.enter);
    expect(focused()?.value, '丙');
    await key(LogicalKeyboardKey.tab);
    expect(focused()?.value, '丁');
    await key(LogicalKeyboardKey.tab);
    expect(focused()?.value, '戊');
    await key(LogicalKeyboardKey.space);
    expect(focused()?.value, '丁');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await key(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(focused()?.value, '丙');
    await key(LogicalKeyboardKey.enter);
    expect(editor.hasPrimaryFocus, isTrue);
    expect(visible.value, ['丁', '乙']);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('标签只订阅自身的选择和门禁变化，不重建无关的筛选项', (tester) async {
    final model = ValueNotifier<List<String>>([]);
    addTearDown(model.dispose);
    final builds = <String>[];
    final saved = Components.instance;
    addTearDown(() => Components.instance = saved);
    Components.instance = _Tags(builds);
    await tester.pumpWidget(
      host(
        TagGroup<String>(
          modelValue: model,
          max: 2,
          child: Wrap(
            children: [
              for (final label in ['甲', '乙', '丙']) Tag(label: label),
            ],
          ),
        ),
      ),
    );
    builds.clear();
    model.value = ['甲'];
    await tester.pump();
    expect(builds, ['甲']);
    builds.clear();
    model.value = ['甲', '乙'];
    await tester.pump();
    expect(builds, unorderedEquals(['乙', '丙']));
    expect(tester.state<TagState>(tags.last).disabled, isTrue);
  });

  testWidgets('移除到卸载之间重复激活旧标签，不重复通知删除或误触主体', (tester) async {
    final visible = ValueNotifier<List<String>>(['甲', '乙']);
    addTearDown(visible.dispose);
    final actions = <String>[];
    await tester.pumpWidget(
      host(
        TagGroup<String>.closable(
          modelValue: visible,
          children: [
            Tag(label: '甲', onPressed: () => actions.add('主体'), onClose: () => actions.add('关闭')),
            const Tag(label: '乙'),
          ],
        ),
      ),
    );
    tester.state<TagState>(tags.first)
      ..close()
      ..close()
      ..press();
    expect(visible.value, ['乙']);
    expect(actions, ['关闭']);
    await tester.pump();
    expect(tags, findsOneWidget);
  });

  testWidgets('自定义外观保留分组门禁、关闭按钮隔离和原始事件取消', (tester) async {
    final model = ValueNotifier<List<String>>(['甲']);
    addTearDown(model.dispose);
    final saved = Components.instance;
    addTearDown(() => Components.instance = saved);
    Components.instance = const _Tags(null);
    var presses = 0;
    var prevent = true;
    await tester.pumpWidget(
      host(
        TagGroup<String>(
          modelValue: model,
          child: Tag(
            label: '甲',
            onClose: () {},
            onPressed: () => presses++,
            event: Event(
              onTap: (event) {
                if (prevent) event.preventDefault();
              },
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
    final close = find.byKey(const ValueKey(#tagClose));
    final pointer = await tester.startGesture(tester.getCenter(close));
    await tester.pump();
    await pointer.up();
    await tester.pump();
    expect(presses, 1);
    expect(find.bySemanticsLabel('删除'), findsOneWidget);
  });

  testWidgets('独立切换可取消默认动作，键盘激活先选中再通知，卸载后不再写入', (tester) async {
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

    final state = tester.state<TagState>(tags);
    state.selected = true;
    expect(model.value, isTrue);
    expect(presses, [true, false]);
    await tester.pumpWidget(const SizedBox.shrink());
    state.selected = false;
    expect(model.value, isTrue);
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
    final close = find.descendant(of: tags, matching: find.byKey(const ValueKey(#tagClose)));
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

class const _Tags(final List<String>? builds) extends Components {
  @override
  TagState createTagState() => _TestTag(builds);
}

class _TestTag(final List<String>? builds) extends TagState {
  @override
  Widget buildTag() {
    if (builds != null) {
      builds!.add(widget.label as String);
      return buildItem(child: widget.label);
    }
    return buildItem(
      style: const .new(minHeight: 48),
      child: Row(
        mainAxisSize: .min,
        children: [
          const Div(child: '内容'),
          buildCloseButton(child: '关', style: const .new(width: 32, height: 32), semanticLabel: '删除'),
        ],
      ),
    );
  }
}
