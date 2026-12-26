import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart' as flutter show Semantics;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/semantics.dart';

const _target = ValueKey('lifecycle-target');
const _parent = ValueKey('lifecycle-parent');

// 在子类内读取受保护的监听状态，保留卸载时解绑的断言。
class _ListenerProbe<T> extends ValueNotifier<T> {
  _ListenerProbe(super.value);

  bool get hasActiveListeners => hasListeners;
}

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: TestFrame(alignment: Alignment.topLeft, child: child),
);

List<String> _labels(ElSemanticsTestBinding binding) => [
  for (final node in binding.reachableNodes)
    if (node.label.isNotEmpty) node.label,
];

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);

  testWidgets(
    'late enable, multiple handles, final disable and re-enable use the current state',
    semanticsEnabled: false,
    (tester) async {
      Widget tree(String value) => _host(
        Div(
          key: _target,
          semantics: Semantics(container: true, label: value, value: value),
          child: 'visual',
        ),
      );
      await tester.pumpWidget(tree('initial'));
      await tester.pumpWidget(tree('before-enable'));
      expect(binding.batches, 0);
      final first = tester.ensureSemantics();
      final second = tester.ensureSemantics();
      var firstDisposed = false;
      var secondDisposed = false;
      try {
        await tester.pump();
        binding.expectSubmittedFields(tester, find.byKey(_target), {#label: 'before-enable', #value: 'before-enable'});
        first.dispose();
        firstDisposed = true;
        await tester.pumpWidget(tree('one-handle'));
        binding.expectSubmittedFields(tester, find.byKey(_target), {#label: 'one-handle'});
        second.dispose();
        secondDisposed = true;
        await tester.pumpWidget(tree('while-disabled'));
        expect(binding.reachableNodes, isEmpty);
        final batches = binding.batches;
        await tester.pumpWidget(tree('latest'));
        expect(binding.batches, batches);
        final restored = tester.ensureSemantics();
        try {
          await tester.pump();
          binding.expectSubmittedFields(tester, find.byKey(_target), {#label: 'latest', #value: 'latest'});
          expect(_labels(binding), ['latest']);
          await reassembleSemantics(tester);
          expect(_labels(binding), ['latest']);
        } finally {
          restored.dispose();
        }
      } finally {
        if (!firstDisposed) first.dispose();
        if (!secondDisposed) second.dispose();
      }
    },
  );

  for (final mode in ['exclude', 'offstage', 'remove']) {
    testWidgets('hidden subtree disappears and restores without stale actions: $mode', (tester) async {
      var taps = 0;
      Widget tree(bool hidden) {
        Widget child = Div(
          key: _target,
          semantics: Semantics(container: true, label: 'visible', onTap: () => taps++),
          style: const Style(width: 100, height: 40),
        );
        child = switch (mode) {
          'exclude' => Div(
            semantics: Semantics(exclude: hidden),
            child: child,
          ),
          'offstage' => Offstage(offstage: hidden, child: child),
          _ => hidden ? const TestBox(width: 0, height: 0) : child,
        };
        return _host(child);
      }

      await tester.pumpWidget(tree(false));
      final initial = binding.expectSubmittedFields(tester, find.byKey(_target), {
        #label: 'visible',
        #actions: SemanticsAction.tap.index,
      });
      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      owner.performAction(initial.id, .tap);
      expect(taps, 1);
      await tester.pumpWidget(tree(true));
      expect(_labels(binding), isEmpty);
      owner.performAction(initial.id, .tap);
      expect(taps, 1);
      await tester.pumpWidget(tree(false));
      final restored = binding.expectSubmittedFields(tester, find.byKey(_target), {
        #label: 'visible',
        #actions: SemanticsAction.tap.index,
      });
      expect(_labels(binding), ['visible']);
      binding.expectGeometry(tester, find.byKey(_target));
      owner.performAction(restored.id, .tap);
      expect(taps, 2);
    });
  }

  testWidgets('merge, split, exclude and recovery publish exactly the intended names', (tester) async {
    Widget tree(String mode) => _host(
      Div(
        key: _parent,
        semantics: Semantics(
          container: true,
          explicitChildNodes: mode != 'merge',
          mergeDescendants: mode == 'merge',
          exclude: mode == 'exclude',
          label: 'group',
        ),
        style: const Style(width: 200, height: 100),
        child: Row(
          children: [
            Div(
              semantics: Semantics(container: true, label: 'first'),
              style: const Style(width: 70, height: 40),
            ),
            Div(
              semantics: Semantics(container: true, label: 'second'),
              style: const Style(width: 70, height: 40),
            ),
          ],
        ),
      ),
    );
    for (final mode in ['split', 'merge', 'exclude', 'split']) {
      await tester.pumpWidget(tree(mode));
      expect(_labels(binding), switch (mode) {
        'merge' => ['group\nfirst\nsecond'],
        'exclude' => <String>[],
        _ => ['group', 'first', 'second'],
      }, reason: mode);
      if (mode == 'merge') {
        final node = binding.expectSubmittedFields(tester, find.byKey(_parent), {#label: 'group\nfirst\nsecond'});
        expect(node.children, isEmpty);
        expect(node.hitChildren, isEmpty);
      }
    }
  });

  for (final official in [false, true]) {
    for (final container in [false, true]) {
      if (official && !container) continue;
      Widget tree(bool reverse) {
        final row = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              if (official)
                flutter.Semantics(
                  key: ValueKey('item-$i'),
                  container: true,
                  label: 'item-$i',
                  sortKey: OrdinalSortKey((reverse ? 2 - i : i).toDouble()),
                  child: const TestBox(width: 60, height: 40),
                )
              else
                Div(
                  key: ValueKey('item-$i'),
                  semantics: Semantics(
                    container: container,
                    properties: SemanticsProperties(
                      label: 'item-$i',
                      sortKey: OrdinalSortKey((reverse ? 2 - i : i).toDouble()),
                    ),
                  ),
                  style: const Style(width: 60, height: 40),
                ),
          ],
        );
        return _host(
          official
              ? flutter.Semantics(key: _parent, container: true, explicitChildNodes: true, child: row)
              : Div(key: _parent, semantics: Semantics(container: true, explicitChildNodes: true), child: row),
        );
      }

      testWidgets('cold sort publishes reverse traversal official=$official container=$container', (tester) async {
        await tester.pumpWidget(tree(true));
        final parent = binding.nodes[tester.getSemantics(find.byKey(_parent)).id]!;
        expect(parent.children.map((id) => binding.nodes[id]!.label), ['item-2', 'item-1', 'item-0']);
      });
    }
  }

  for (final official in [false, true]) {
    for (final container in [false, true]) {
      if (official && !container) continue;
      Widget tree(bool blocked) {
        final content = TestBox(
          width: 200,
          height: 100,
          child: Stack(
            children: [
              if (official)
                flutter.Semantics(container: true, label: 'behind', child: const TestBox(width: 100, height: 60))
              else
                Div(
                  semantics: Semantics(container: true, label: 'behind'),
                  style: const Style(width: 100, height: 60),
                ),
              if (official)
                BlockSemantics(
                  blocking: blocked,
                  child: flutter.Semantics(
                    container: true,
                    label: 'front',
                    child: const TestBox(width: 100, height: 60),
                  ),
                )
              else
                Div(
                  semantics: Semantics(container: container, label: 'front', blockPreviousSemantics: blocked),
                  style: const Style(width: 100, height: 60),
                ),
            ],
          ),
        );
        return _host(
          official
              ? flutter.Semantics(container: true, explicitChildNodes: true, child: content)
              : Div(semantics: Semantics(container: true, explicitChildNodes: true), child: content),
        );
      }

      testWidgets('cold modal blocking removes earlier siblings official=$official container=$container', (
        tester,
      ) async {
        await tester.pumpWidget(tree(true));
        expect(_labels(binding), ['front']);
      });
      testWidgets('modal blocking changes invalidate siblings official=$official container=$container', (tester) async {
        for (final blocked in [false, true, false, true, false]) {
          await tester.pumpWidget(tree(blocked));
          expect(_labels(binding).toSet(), blocked ? {'front'} : {'behind', 'front'});
          expect(binding.hitTestSemantics(const Offset(10, 10) * tester.view.devicePixelRatio)?.label, 'front');
        }
      });
    }
  }

  for (final container in [false, true]) {
    for (final stateful in [false, true]) {
      testWidgets('modal blocking preserves content container=$container stateful=$stateful', (tester) async {
        const contentKey = ValueKey('blocking-content');
        var taps = 0;
        Widget tree(bool blocked) => _host(
          Div(
            semantics: Semantics(container: true, explicitChildNodes: true),
            child: Stack(
              children: [
                Div(style: const Style(width: 100, height: 60), child: 'behind'),
                Div(
                  key: _target,
                  semantics: Semantics(
                    container: container,
                    blockPreviousSemantics: blocked,
                    button: true,
                    onTap: () => taps++,
                  ),
                  style: const Style(width: 100, height: 60),
                  child: stateful
                      ? StatefulBuilder(
                          key: contentKey,
                          builder: (context, setState) => const Div(child: 'front'),
                        )
                      : 'front',
                ),
              ],
            ),
          ),
        );

        Object? initialState;
        Rect? initialRect;
        for (final blocked in [false, true, false, true, false]) {
          await tester.pumpWidget(tree(blocked));
          final labels = _labels(binding);
          expect(labels.toSet(), blocked ? {'front'} : {'behind', 'front'});
          expect(labels.where((label) => label == 'front'), hasLength(1));
          final node = tester.getSemantics(find.byKey(_target));
          expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
          binding.expectSubmittedFields(tester, find.byKey(_target), {
            #actions: SemanticsAction.tap.index,
            if (!stateful) #label: 'front',
          });
          final previousTaps = taps;
          tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(node.id, .tap);
          expect(taps, previousTaps + 1);
          binding.expectGeometry(tester, find.byKey(_target));
          final rect = tester.getRect(find.byKey(_target));
          initialRect ??= rect;
          expect(rect, initialRect);
          if (stateful) {
            final state = tester.state(find.byKey(contentKey));
            initialState ??= state;
            expect(identical(state, initialState), isTrue, reason: '阻断切换不能重建子内容的 State');
          }
        }
      });
    }
  }

  testWidgets('ValueListenable content switches scalar, rich text, widget and empty without ghosts', (tester) async {
    final source = ValueNotifier<Object?>('initial😀');
    addTearDown(source.dispose);
    final div = Div(key: _target, semantics: Semantics(container: true, explicitChildNodes: true), child: source);
    await tester.pumpWidget(_host(div));
    for (final (content, expected) in <(Object?, List<String>)>[
      ('initial😀', ['initial😀']),
      (42, ['42']),
      (const TextSpan(text: 'rich😀'), ['rich😀']),
      (
        Div(
          semantics: Semantics(container: true, label: 'widget-child'),
          child: 'visual',
        ),
        ['widget-child'],
      ),
      (null, []),
      ('restored', ['restored']),
    ]) {
      source.value = content;
      await tester.pump();
      expect(_labels(binding), expected);
      for (final label in _labels(binding)) {
        expectWellFormedSemanticsText(label);
      }
    }
    await reassembleSemantics(tester);
    expect(_labels(binding), ['restored']);
  });

  testWidgets('switching notifier detaches the old source and tracks only the replacement', (tester) async {
    final first = _ListenerProbe('first');
    final second = _ListenerProbe('second');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    Widget tree(ValueNotifier<String> source) =>
        _host(Div(key: _target, semantics: Semantics(container: true), child: source));
    await tester.pumpWidget(tree(first));
    expect(_labels(binding), ['first']);
    await tester.pumpWidget(tree(second));
    expect(_labels(binding), ['second']);
    final batches = binding.batches;
    first.value = 'stale';
    await tester.pump();
    expect(binding.batches, batches);
    second.value = 'latest';
    await tester.pump();
    expect(_labels(binding), ['latest']);
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
    expect(first.hasActiveListeners, isFalse);
    expect(second.hasActiveListeners, isFalse);
    expect(binding.reachableNodes.where((node) => node.label.isNotEmpty), isEmpty);
  });

  testWidgets('GlobalKey reparent changes ancestry and geometry without duplicating the subtree', (tester) async {
    final key = GlobalKey();
    Widget tree(bool right) {
      final child = Div(
        key: key,
        semantics: Semantics(container: true, label: 'moving'),
        style: const Style(width: 60, height: 30),
      );
      return _host(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 2; i++)
              Div(
                key: ValueKey('parent-$i'),
                semantics: Semantics(container: true, explicitChildNodes: true, label: 'parent-$i'),
                style: Style(width: 150, height: 80, padding: EdgeInsets.all(i == 0 ? 8 : 20)),
                child: right == (i == 1) ? child : const TestBox(width: 0, height: 0),
              ),
          ],
        ),
      );
    }

    Element? element;
    for (final right in [false, true, false]) {
      await tester.pumpWidget(tree(right));
      element ??= tester.element(find.byKey(key));
      expect(tester.element(find.byKey(key)), same(element));
      expect(_labels(binding).where((label) => label == 'moving'), hasLength(1));
      final moving = tester.getSemantics(find.byKey(key)).id;
      final parent = tester.getSemantics(find.byKey(ValueKey('parent-${right ? 1 : 0}'))).id;
      expect(binding.nodes[parent]!.children, contains(moving));
      binding.expectGeometry(tester, find.byKey(key));
    }
    await reassembleSemantics(tester);
    expect(_labels(binding).where((label) => label == 'moving'), hasLength(1));
  });

  testWidgets('focus transfer, explicit override, disable and recovery submit current focus flags', (tester) async {
    final first = FocusNode();
    final second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    Widget tree({bool disabled = false, bool? override}) => _host(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Div(
            key: _target,
            focusNode: first,
            disabled: disabled,
            semantics: Semantics(
              container: true,
              properties: SemanticsProperties(label: 'first', focused: override),
            ),
            style: const Style(width: 80, height: 40),
          ),
          Div(
            key: _parent,
            focusNode: second,
            semantics: Semantics(container: true, label: 'second'),
            style: const Style(width: 80, height: 40),
          ),
        ],
      ),
    );
    await tester.pumpWidget(tree());
    first.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    await tester.pump();
    binding.expectSubmittedFields(tester, find.byKey(_target), {#flags: ui.SemanticsFlags(isFocused: .isTrue)});
    second.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    await tester.pump();
    binding.expectSubmittedFields(tester, find.byKey(_target), {#flags: ui.SemanticsFlags(isFocused: .isFalse)});
    binding.expectSubmittedFields(tester, find.byKey(_parent), {#flags: ui.SemanticsFlags(isFocused: .isTrue)});
    first.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    await tester.pump();
    await tester.pumpWidget(tree(override: false));
    expect(first.hasPrimaryFocus, isTrue);
    binding.expectSubmittedFields(tester, find.byKey(_target), {#flags: ui.SemanticsFlags(isFocused: .isFalse)});
    await tester.pumpWidget(tree(disabled: true));
    await tester.pump();
    expect(first.hasPrimaryFocus, isFalse);
    binding.expectSubmittedFields(tester, find.byKey(_target), {#flags: ui.SemanticsFlags.none});
    await tester.pumpWidget(tree());
    first.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    await tester.pump();
    binding.expectSubmittedFields(tester, find.byKey(_target), {#flags: ui.SemanticsFlags(isFocused: .isTrue)});
  });
}
