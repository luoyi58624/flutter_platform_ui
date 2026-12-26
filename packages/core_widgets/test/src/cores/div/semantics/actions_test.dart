import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/semantics.dart';

const _target = ValueKey('action-target');

Widget _host(SemanticsProperties properties, {bool block = false}) => Directionality(
  textDirection: TextDirection.ltr,
  child: TestFrame(
    alignment: Alignment.topLeft,
    child: Div(
      key: _target,
      semantics: Semantics(container: true, blockUserActions: block, properties: properties),
      style: const Style(width: 120, height: 60),
    ),
  ),
);

typedef _ActionCase = ({SemanticsAction action, SemanticsProperties Function(VoidCallback call) properties});

List<_ActionCase> _actions() => [
  (action: .tap, properties: (call) => SemanticsProperties(label: 'action', onTap: call)),
  (action: .longPress, properties: (call) => SemanticsProperties(label: 'action', onLongPress: call)),
  (action: .scrollLeft, properties: (call) => SemanticsProperties(label: 'action', onScrollLeft: call)),
  (action: .scrollRight, properties: (call) => SemanticsProperties(label: 'action', onScrollRight: call)),
  (action: .scrollUp, properties: (call) => SemanticsProperties(label: 'action', onScrollUp: call)),
  (action: .scrollDown, properties: (call) => SemanticsProperties(label: 'action', onScrollDown: call)),
  (action: .increase, properties: (call) => SemanticsProperties(label: 'action', onIncrease: call)),
  (action: .decrease, properties: (call) => SemanticsProperties(label: 'action', onDecrease: call)),
  (action: .copy, properties: (call) => SemanticsProperties(label: 'action', onCopy: call)),
  (action: .cut, properties: (call) => SemanticsProperties(label: 'action', onCut: call)),
  (action: .paste, properties: (call) => SemanticsProperties(label: 'action', onPaste: call)),
  (action: .dismiss, properties: (call) => SemanticsProperties(label: 'action', onDismiss: call)),
  (action: .focus, properties: (call) => SemanticsProperties(label: 'action', onFocus: call)),
  (action: .expand, properties: (call) => SemanticsProperties(label: 'action', onExpand: call)),
  (action: .collapse, properties: (call) => SemanticsProperties(label: 'action', onCollapse: call)),
  (
    action: .didGainAccessibilityFocus,
    properties: (call) => SemanticsProperties(label: 'action', onDidGainAccessibilityFocus: call),
  ),
  (
    action: .didLoseAccessibilityFocus,
    properties: (call) => SemanticsProperties(label: 'action', onDidLoseAccessibilityFocus: call),
  ),
];

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);

  for (final spec in _actions()) {
    testWidgets('submitted action is exact, replaces callback and removes stale handler: ${spec.action.name}', (
      tester,
    ) async {
      final calls = <String>[];
      await tester.pumpWidget(_host(spec.properties(() => calls.add('first'))));
      final first = binding.expectSubmittedFields(tester, find.byKey(_target), {#actions: spec.action.index});
      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      owner.performAction(first.id, spec.action);
      expect(calls, ['first']);

      await tester.pumpWidget(_host(spec.properties(() => calls.add('replacement'))));
      final replacement = binding.expectSubmittedFields(tester, find.byKey(_target), {#actions: spec.action.index});
      expect(replacement.id, first.id);
      owner.performAction(replacement.id, spec.action);
      expect(calls, ['first', 'replacement'], reason: '不能继续调用缓存的旧闭包，也不能重复派发');

      await tester.pumpWidget(_host(const SemanticsProperties(label: 'action')));
      binding.expectSubmittedFields(tester, find.byKey(_target), {#actions: 0});
      owner.performAction(first.id, spec.action);
      expect(calls, ['first', 'replacement'], reason: '移除动作后，已知 ID 也不能调用旧回调');
      await tester.pumpWidget(const TestBox(width: 0, height: 0));
      expect(binding.reachableNodes.where((node) => node.id == first.id), isEmpty);
      owner.performAction(first.id, spec.action);
      expect(calls, ['first', 'replacement'], reason: '卸载后不能执行旧回调');
    });
  }

  for (final action in [
    SemanticsAction.moveCursorForwardByCharacter,
    SemanticsAction.moveCursorBackwardByCharacter,
    SemanticsAction.moveCursorForwardByWord,
    SemanticsAction.moveCursorBackwardByWord,
  ]) {
    testWidgets('cursor action preserves extendSelection argument: ${action.name}', (tester) async {
      final calls = <bool>[];
      final properties = SemanticsProperties(
        label: 'editor',
        textField: true,
        onMoveCursorForwardByCharacter: action == .moveCursorForwardByCharacter ? calls.add : null,
        onMoveCursorBackwardByCharacter: action == .moveCursorBackwardByCharacter ? calls.add : null,
        onMoveCursorForwardByWord: action == .moveCursorForwardByWord ? calls.add : null,
        onMoveCursorBackwardByWord: action == .moveCursorBackwardByWord ? calls.add : null,
      );
      await tester.pumpWidget(_host(properties));
      final record = binding.expectSubmittedFields(tester, find.byKey(_target), {#actions: action.index});
      for (final extend in [false, true, false]) {
        tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(record.id, action, extend);
      }
      expect(calls, [false, true, false]);
    });
  }

  testWidgets('setText and reversed UTF16 selection update business state and next submission', (tester) async {
    final text = ValueNotifier('a😀b');
    final selection = ValueNotifier(const TextSelection(baseOffset: 3, extentOffset: 1));
    addTearDown(text.dispose);
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: text,
        builder: (_, value, _) => ValueListenableBuilder(
          valueListenable: selection,
          builder: (_, range, _) => _host(
            SemanticsProperties(
              label: 'editor',
              value: value,
              textField: true,
              currentValueLength: value.length,
              maxValueLength: 40,
              onSetText: (value) => text.value = value,
              onSetSelection: (value) => selection.value = value,
            ),
          ),
        ),
      ),
    );
    final target = binding.expectSubmittedFields(tester, find.byKey(_target), {
      #value: 'a😀b',
      #currentValueLength: 4,
      #actions: SemanticsAction.setText.index | SemanticsAction.setSelection.index,
    });
    tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(target.id, .setText, '新😀文本');
    expect(text.value, '新😀文本');
    await tester.pump();
    binding.expectSubmittedFields(tester, find.byKey(_target), {#value: '新😀文本', #currentValueLength: 5});
    tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(target.id, .setSelection, {
      'base': 5,
      'extent': 1,
    });
    expect(selection.value, const TextSelection(baseOffset: 5, extentOffset: 1));
    await tester.pump();
    // SemanticsProperties 没有 textSelection 参数；选择动作的参数由业务回调负责接收。
    binding.expectSubmittedFields(tester, find.byKey(_target), {
      #value: '新😀文本',
      #textSelectionBase: -1,
      #textSelectionExtent: -1,
    });
  });

  testWidgets('blocking user actions removes editing actions too and restores the latest callbacks', (tester) async {
    final calls = <String>[];
    SemanticsProperties properties(String generation) => SemanticsProperties(
      label: 'editor',
      textField: true,
      value: 'value',
      onTap: () => calls.add('$generation tap'),
      onLongPress: () => calls.add('$generation long'),
      onSetText: (value) => calls.add('$generation $value'),
      onCopy: () => calls.add('$generation copy'),
    );
    for (final (step, blocked) in [false, true, false].indexed) {
      final generation = 'step-$step';
      await tester.pumpWidget(_host(properties(generation), block: blocked));
      // 当前 SDK 的 blockUserActions 也屏蔽 setText/copy，按官方行为检查完整动作位图。
      final expected = blocked
          ? 0
          : SemanticsAction.setText.index |
                SemanticsAction.copy.index |
                SemanticsAction.tap.index |
                SemanticsAction.longPress.index;
      final record = binding.expectSubmittedFields(tester, find.byKey(_target), {
        #label: 'editor',
        #value: 'value',
        #actions: expected,
      });
      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      // performAction 是底层入口，会绕过 SDK 的 blockUserActions 公布位图；只派发实际公布的动作。
      if (!blocked) {
        owner.performAction(record.id, .tap);
        owner.performAction(record.id, .longPress);
        owner.performAction(record.id, .setText, 'edit');
        owner.performAction(record.id, .copy);
      }
    }
    expect(calls, [
      'step-0 tap',
      'step-0 long',
      'step-0 edit',
      'step-0 copy',
      'step-2 tap',
      'step-2 long',
      'step-2 edit',
      'step-2 copy',
    ]);
  });

  testWidgets('semantic toggle updates selected state and value after every activation', (tester) async {
    var selected = false;
    var activations = 0;
    late StateSetter update;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return _host(
            SemanticsProperties(
              label: 'selection',
              selected: selected,
              value: selected ? 'yes' : 'no',
              onTap: () => update(() {
                selected = !selected;
                activations++;
              }),
            ),
          );
        },
      ),
    );
    for (var step = 0; step < 4; step++) {
      final record = binding.expectSubmittedFields(tester, find.byKey(_target), {
        #value: selected ? 'yes' : 'no',
        #flags: ui.SemanticsFlags(isSelected: selected ? .isTrue : .isFalse),
        #actions: SemanticsAction.tap.index,
      });
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(record.id, .tap);
      await tester.pump();
      expect(activations, step + 1);
      binding.expectSubmittedFields(tester, find.byKey(_target), {#value: selected ? 'yes' : 'no'});
    }
    expect(selected, isFalse);
  });
}
