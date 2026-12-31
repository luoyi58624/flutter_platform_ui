import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart' as flutter show Semantics;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/semantics.dart';
import 'actions.dart' as actions;
import 'lifecycle.dart' as lifecycle;

const _target = ValueKey('subject');
const _reference = ValueKey('reference');

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr}) => Directionality(
  textDirection: direction,
  child: TestFrame(alignment: Alignment.topLeft, child: child),
);

Widget _subject(SemanticsProperties properties) => Div(
  key: _target,
  semantics: Semantics(container: true, properties: properties),
  style: const Style(width: 120, height: 60),
  child: const TestBox(width: 0, height: 0),
);

typedef _PropertyCase = ({String name, SemanticsProperties properties, Map<Symbol, Object?> expected});

List<_PropertyCase> _propertyCases() => [
  (
    name: 'text and direction',
    properties: const SemanticsProperties(label: '名称😀', value: '值', hint: '提示', tooltip: '工具提示', textDirection: .rtl),
    expected: {#label: '名称😀', #value: '值', #hint: '提示', #tooltip: '工具提示', #textDirection: TextDirection.rtl},
  ),
  for (final enabled in [false, true])
    (
      name: 'button enabled=$enabled',
      properties: SemanticsProperties(label: 'button', button: true, enabled: enabled),
      expected: {#flags: ui.SemanticsFlags(isButton: true, isEnabled: enabled ? .isTrue : .isFalse)},
    ),
  for (final selected in [false, true])
    (
      name: 'selected=$selected',
      properties: SemanticsProperties(label: 'option', selected: selected),
      expected: {#flags: ui.SemanticsFlags(isSelected: selected ? .isTrue : .isFalse)},
    ),
  for (final checked in [false, true])
    (
      name: 'checked=$checked',
      properties: SemanticsProperties(label: 'radio', checked: checked, inMutuallyExclusiveGroup: true),
      expected: {#flags: ui.SemanticsFlags(isChecked: checked ? .isTrue : .isFalse, isInMutuallyExclusiveGroup: true)},
    ),
  (
    name: 'mixed checkbox',
    properties: const SemanticsProperties(label: 'mixed', checked: false, mixed: true),
    expected: {#flags: ui.SemanticsFlags(isChecked: .mixed)},
  ),
  for (final active in [false, true])
    (
      name: 'toggle and expansion=$active',
      properties: SemanticsProperties(label: 'toggle', toggled: active, expanded: active),
      expected: {
        #flags: ui.SemanticsFlags(isToggled: active ? .isTrue : .isFalse, isExpanded: active ? .isTrue : .isFalse),
      },
    ),
  (
    name: 'text editing metadata',
    properties: const SemanticsProperties(
      label: 'editor',
      value: 'a😀b',
      textField: true,
      readOnly: true,
      obscured: true,
      multiline: true,
      maxValueLength: 12,
      currentValueLength: 4,
      inputType: ui.SemanticsInputType.email,
    ),
    expected: {
      #value: 'a😀b',
      #maxValueLength: 12,
      #currentValueLength: 4,
      #inputType: ui.SemanticsInputType.email,
      #flags: ui.SemanticsFlags(isTextField: true, isReadOnly: true, isObscured: true, isMultiline: true),
    },
  ),
  (
    name: 'slider limits and adjacent values',
    properties: const SemanticsProperties(
      label: 'volume',
      slider: true,
      value: '50',
      increasedValue: '55',
      decreasedValue: '45',
      minValue: '0',
      maxValue: '100',
    ),
    expected: {
      #flags: ui.SemanticsFlags(isSlider: true),
      #value: '50',
      #increasedValue: '55',
      #decreasedValue: '45',
      #minValue: '0',
      #maxValue: '100',
    },
  ),
  (
    name: 'form relationships',
    properties: const SemanticsProperties(
      label: 'email',
      identifier: 'email-field',
      isRequired: true,
      validationResult: .invalid,
      controlsNodes: {'suggestions'},
    ),
    expected: {
      #identifier: 'email-field',
      #flags: ui.SemanticsFlags(isRequired: .isTrue),
      #validationResult: ui.SemanticsValidationResult.invalid,
      #controlsNodes: ['suggestions'],
    },
  ),
  (
    name: 'link and heading',
    properties: SemanticsProperties(
      label: 'documentation',
      link: true,
      linkUrl: Uri.parse('https://example.com/docs'),
      header: true,
      headingLevel: 2,
    ),
    expected: {
      #flags: ui.SemanticsFlags(isLink: true, isHeader: true),
      #linkUrl: 'https://example.com/docs',
      #headingLevel: 2,
    },
  ),
  (
    name: 'live region',
    properties: const SemanticsProperties(label: 'status', liveRegion: true),
    expected: {#flags: ui.SemanticsFlags(isLiveRegion: true)},
  ),
  (
    name: 'structural role',
    properties: const SemanticsProperties(label: 'status', role: .status),
    expected: {#role: ui.SemanticsRole.status},
  ),
  (
    name: 'image and keyboard key',
    properties: const SemanticsProperties(label: 'key', image: true, keyboardKey: true),
    expected: {#flags: ui.SemanticsFlags(isImage: true, isKeyboardKey: true)},
  ),
  for (final focused in [false, true])
    (
      name: 'explicit focus=$focused',
      properties: SemanticsProperties(label: 'focus', focused: focused),
      expected: {#flags: ui.SemanticsFlags(isFocused: focused ? .isTrue : .isFalse)},
    ),
];

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);
  group('actions', () => actions.register(binding));
  group('lifecycle', () => lifecycle.register(binding));

  for (final spec in _propertyCases()) {
    testWidgets('submitted properties match explicit contract and Flutter: ${spec.name}', (tester) async {
      await tester.pumpWidget(
        _host(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              flutter.Semantics.fromProperties(
                key: _reference,
                container: true,
                properties: spec.properties,
                child: const TestBox(width: 120, height: 60),
              ),
              _subject(spec.properties),
            ],
          ),
        ),
      );
      final actual = binding.expectSubmittedFields(tester, find.byKey(_target), spec.expected);
      final reference = binding.nodes[tester.getSemantics(find.byKey(_reference)).id]!;
      // 位置和分配 ID 不同；其余 SDK 入参必须一致，新增字段也自动参加对照。
      const structural = {
        #id,
        #transform,
        #hitTestTransform,
        #childrenInTraversalOrder,
        #childrenInHitTestOrder,
        #traversalParent,
      };
      for (final entry in reference.fields.entries) {
        if (!structural.contains(entry.key)) {
          expect(actual.fields[entry.key], entry.value, reason: '${spec.name}: ${entry.key}');
        }
      }
      expect(actual.children, isEmpty);
      expect(actual.hitChildren, isEmpty);
      binding.expectGeometry(tester, find.byKey(_target));
    });
  }

  testWidgets('all property groups update in place and clear the preceding group without stale fields', (tester) async {
    int? identity;
    for (final spec in _propertyCases()) {
      await tester.pumpWidget(
        _host(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              flutter.Semantics.fromProperties(
                key: _reference,
                container: true,
                properties: spec.properties,
                child: const TestBox(width: 120, height: 60),
              ),
              _subject(spec.properties),
            ],
          ),
        ),
      );
      final actual = binding.expectSubmittedFields(tester, find.byKey(_target), spec.expected);
      identity ??= actual.id;
      expect(actual.id, identity, reason: spec.name);
      final reference = binding.nodes[tester.getSemantics(find.byKey(_reference)).id]!;
      const structural = {
        #id,
        #transform,
        #hitTestTransform,
        #childrenInTraversalOrder,
        #childrenInHitTestOrder,
        #traversalParent,
      };
      for (final entry in reference.fields.entries) {
        if (!structural.contains(entry.key)) {
          expect(actual.fields[entry.key], entry.value, reason: '更新 ${spec.name} 后 ${entry.key} 必须与官方一致');
        }
      }
    }
    await reassembleSemantics(tester);
    binding.expectSubmittedFields(tester, find.byKey(_target), _propertyCases().last.expected);
  });

  testWidgets('route scope, route title and live-region updates reach every submitted batch', (tester) async {
    Widget tree(bool live) => _host(
      Div(
        key: _target,
        semantics: Semantics(
          container: true,
          explicitChildNodes: true,
          properties: const SemanticsProperties(scopesRoute: true),
        ),
        child: Div(
          key: _reference,
          semantics: Semantics(
            container: true,
            properties: SemanticsProperties(
              label: live ? 'updated title' : 'title',
              namesRoute: true,
              liveRegion: live,
            ),
          ),
          child: 'visual',
        ),
      ),
    );
    for (final live in [false, true, false]) {
      final before = binding.submissions.length;
      await tester.pumpWidget(tree(live));
      final route = binding.expectSubmittedFields(tester, find.byKey(_target), {
        #flags: ui.SemanticsFlags(scopesRoute: true),
      });
      final title = binding.expectSubmittedFields(tester, find.byKey(_reference), {
        #label: live ? 'updated title' : 'title',
        #flags: ui.SemanticsFlags(namesRoute: true, isLiveRegion: live),
      });
      final batches = binding.submissions.skip(before).toList();
      expect(batches, isNotEmpty, reason: '不能没有实际提交还声称状态已同步');
      for (final batch in batches) {
        expect(batch.reachable[route.id]!.fields[#flags], ui.SemanticsFlags(scopesRoute: true));
        expect(batch.reachable[title.id]!.fields[#flags], ui.SemanticsFlags(namesRoute: true, isLiveRegion: live));
        expect(batch.reachable[title.id]!.label, live ? 'updated title' : 'title');
      }
    }
  });

  testWidgets('metadata removal clears every old field in the same submitted node', (tester) async {
    final populated = SemanticsProperties(
      label: 'old',
      hint: 'old hint',
      value: 'old value',
      tooltip: 'old tooltip',
      identifier: 'old-id',
      textField: true,
      readOnly: true,
      focused: true,
      isRequired: true,
      maxValueLength: 20,
      currentValueLength: 9,
      inputType: .email,
      validationResult: .invalid,
      controlsNodes: {'old-popup'},
      role: .status,
      onSetText: (_) {},
      onSetSelection: (_) {},
    );
    await tester.pumpWidget(_host(_subject(populated)));
    final old = binding.expectSubmittedFields(tester, find.byKey(_target), {#label: 'old', #value: 'old value'});
    final first = binding.submissions.last;
    await tester.pumpWidget(_host(_subject(const SemanticsProperties(label: 'new'))));
    final current = binding.expectSubmittedFields(tester, find.byKey(_target), {
      #label: 'new',
      #hint: '',
      #value: '',
      #tooltip: '',
      #identifier: '',
      #flags: ui.SemanticsFlags.none,
      #maxValueLength: -1,
      #currentValueLength: -1,
      #textSelectionBase: -1,
      #textSelectionExtent: -1,
      #inputType: ui.SemanticsInputType.none,
      #validationResult: ui.SemanticsValidationResult.none,
      #controlsNodes: null,
      #role: ui.SemanticsRole.none,
      #actions: 0,
    });
    expect(current.id, old.id);
    expect(first.reachable[old.id]!.fields[#value], 'old value', reason: '后续提交不能污染历史证据');
    expect(first.reachable[old.id]!.fields[#controlsNodes], ['old-popup']);
    expect(() => first.reachable.clear(), throwsUnsupportedError);
    expect(() => (old.fields[#controlsNodes] as List).clear(), throwsUnsupportedError);
  });

  testWidgets('attributed Unicode text and locale reach the engine without truncation', (tester) async {
    final attribute = ui.LocaleStringAttribute(range: const TextRange(start: 0, end: 4), locale: const Locale('fr'));
    final properties = SemanticsProperties(
      attributedLabel: AttributedString('a😀b', attributes: [attribute]),
      attributedValue: AttributedString('值😀'),
      attributedHint: AttributedString('提示'),
    );
    await tester.pumpWidget(
      _host(
        Div(
          key: _target,
          semantics: Semantics(container: true, localeForSubtree: const Locale('fr'), properties: properties),
          child: '不应重复朗读',
        ),
      ),
    );
    final record = binding.expectSubmittedFields(tester, find.byKey(_target), {
      #label: 'a😀b',
      #value: '值😀',
      #hint: '提示',
      #labelAttributes: [attribute],
      #locale: const Locale('fr'),
    });
    expectWellFormedSemanticsText(record.label);
    expectWellFormedSemanticsText(record.fields[#value] as String);
    expect(binding.reachableNodes.where((node) => node.label.contains('不应重复朗读')), isEmpty);
  });

  testWidgets('shared declaration resolves LTR and RTL per host and updates inherited direction', (tester) async {
    final declaration = Semantics(container: true, label: '共享');
    Widget tree(TextDirection direction) => _host(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Div(
            style: Style(direction: direction),
            child: Div(key: _target, semantics: declaration, child: 'visual'),
          ),
          Div(
            style: Style(direction: direction == .ltr ? .rtl : .ltr),
            child: Div(key: _reference, semantics: declaration, child: 'visual'),
          ),
        ],
      ),
    );
    for (final direction in [TextDirection.ltr, TextDirection.rtl, TextDirection.ltr]) {
      await tester.pumpWidget(tree(direction));
      binding.expectSubmittedFields(tester, find.byKey(_target), {#label: '共享', #textDirection: direction});
      binding.expectSubmittedFields(tester, find.byKey(_reference), {
        #label: '共享',
        #textDirection: direction == .ltr ? TextDirection.rtl : TextDirection.ltr,
      });
    }
  });

  testWidgets('custom actions are defined, dispatched once, replaced and removed', (tester) async {
    const firstAction = CustomSemanticsAction(label: '归档');
    const secondAction = CustomSemanticsAction(label: '恢复');
    final calls = <String>[];
    Future<ElSemanticsRecord> build(CustomSemanticsAction? action, String name) async {
      await tester.pumpWidget(
        _host(
          _subject(
            SemanticsProperties(
              label: 'item',
              customSemanticsActions: action == null ? null : {action: () => calls.add(name)},
            ),
          ),
        ),
      );
      return binding.expectSubmittedFields(tester, find.byKey(_target), {#label: 'item'});
    }

    final first = await build(firstAction, 'first');
    final firstId = (first.fields[#additionalActions] as List).single as int;
    expect(binding.customActions[firstId]![#label], '归档');
    tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
      first.id,
      SemanticsAction.customAction,
      firstId,
    );
    final second = await build(secondAction, 'second');
    final secondId = (second.fields[#additionalActions] as List).single as int;
    expect(secondId, isNot(firstId));
    expect(binding.customActions[secondId]![#label], '恢复');
    tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
      second.id,
      SemanticsAction.customAction,
      secondId,
    );
    final removed = await build(null, 'removed');
    expect(removed.fields[#additionalActions], isEmpty);
    expect(removed.actions & SemanticsAction.customAction.index, 0);
    expect(calls, ['first', 'second']);
  });
}
