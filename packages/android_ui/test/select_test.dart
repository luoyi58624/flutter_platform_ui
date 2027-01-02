import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

class _SelectIcons extends AndroidPlatformIcons {
  const _SelectIcons();
  @override
  IconData get check => Icons.done_all;
  @override
  IconData get close => Icons.clear;
  @override
  IconData get expand => Icons.add;
  @override
  IconData get collapse => Icons.remove;
}

void main() {
  const options = [
    SelectOption(value: 'a', label: 'Alpha'),
    SelectOption(value: 'b', label: 'Beta'),
    SelectOption(value: 'c', label: 'Gamma', disabled: true),
  ];
  Finder frame(SelectState state) => find.byWidgetPredicate((w) => w is Div && w.focusNode == state.triggerFocusNode);
  Finder row(String value) => find.byKey(ValueKey(value));

  testWidgets('44 高/4 圆角输入卡面、48 箭头槽，焦点 2 像素描边与菜单海拔/行样式', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 280,
          child: Select(key: key, modelValue: model, options: options),
        ),
      ),
    );
    final state = key.currentState!;
    expect(tester.getSize(frame(state)).height, 44);
    final style = tester.widget<Div>(frame(state)).style!;
    expect(style.borderRadius, BorderRadius.circular(4));
    expect((style.fontSize, style.lineHeight), (16, 1.5));
    expect(
      find.byWidgetPredicate((w) => w is Div && w.style?.width == 48 && w.child == Icons.arrow_drop_down),
      findsOneWidget,
    );
    await tester.tap(frame(state));
    await tester.pumpAndSettle();
    final border = tester.renderObject<RenderDiv>(frame(state)).committedResolvedStyle.box.border!;
    expect(border.borderTop.borderWidth, 2);
    expect(border.borderTop.borderColor, Div.of(tester.element(frame(state))).primary);
    expect(find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == AndroidShadow.menu), findsOneWidget);
    expect(tester.getSize(row('b')).height, 48);
    expect(tester.widget<Div>(row('b')).style!.fontSize, 16);
    expect(tester.widget<Div>(row('b')).style!.onTap?.bgColor, isNull);
    expect(tester.widget<Div>(row('c')).disabled, true);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Icons.check), findsOneWidget);
    await tester.tap(row('b'));
    await tester.pumpAndSettle();
    expect(state.value, 'b');
    expect(state.isOpen, false);
  });

  testWidgets('局部切换候选面板底色后重新选色，键盘活动项沿用菜单焦点层', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    const background = Color(0xff191820);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 280,
          child: Select(
            key: key,
            value: 'a',
            options: options,
            panelStyle: const .new(bgColor: background),
          ),
        ),
      ),
    );
    await tester.tap(frame(key.currentState!));
    await tester.pumpAndSettle();
    final vars = Div.of(tester.element(row('b')));
    expect(vars.currentBgColor, background);
    expect(tester.widget<Div>(row('b')).style!.color, white);
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption!.value, 'b');
    final active = tester.widget<Div>(row('b')).style!;
    expect(active.bgColor, active.onFocusVisible!.bgColor);
    expect(active.bgColor, isNotNull);
    await tester.sendKeyEvent(.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('局部 RTL 把文字起始留白移到右边，箭头槽贴左，不依赖宿主样式方向', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final field = SizedBox(
      width: 280,
      child: Select(key: key, value: 'a', options: options),
    );
    final label = find.byWidgetPredicate((w) => w is Div && w.child == 'Alpha');
    final arrow = find.byWidgetPredicate((w) => w is Div && w.child == Icons.arrow_drop_down);
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(AndroidTestHost.build(Directionality(textDirection: direction, child: field)));
      final bounds = tester.getRect(frame(key.currentState!));
      final text = tester.getRect(label);
      final slot = tester.getRect(arrow);
      expect(slot.width, 48);
      if (direction == .rtl) {
        expect(bounds.right - text.right, 12);
        expect(slot.left, bounds.left);
      } else {
        expect(text.left - bounds.left, 12);
        expect(slot.right, bounds.right);
      }
    }
  });

  testWidgets('可定制清除操作的提示与读屏名称', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 280,
          child: Select(value: 'a', options: options, clearable: true, clearLabel: '移除目的地'),
        ),
      ),
    );
    expect(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == '移除目的地'), findsOneWidget);
  });

  testWidgets('搜索点击与清除保留焦点/输入法，箭头独立开闭，清除不重开', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 280,
          child: Select(key: key, modelValue: model, searchable: true, clearable: true, options: options),
        ),
      ),
    );
    final state = key.currentState!;
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    state.searchInputKey.currentState!
      ..selectAll()
      ..insertText('Be');
    await tester.pumpAndSettle();
    expect(state.visibleOptions.map((o) => o.value), ['b']);
    await tester.tap(row('b'));
    await tester.pumpAndSettle();
    expect(state.value, 'b');
    expect(state.triggerFocusNode.hasPrimaryFocus, true);
    expect(tester.testTextInput.hasAnyClients, true);
    await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == '清除选择'));
    await tester.pumpAndSettle();
    expect(state.value, isNull);
    expect(state.isOpen, false);
    await tester.tap(find.byKey(ValueKey('select-toggle')));
    await tester.pumpAndSettle();
    expect(state.isOpen, true);
    await tester.tap(find.byKey(ValueKey('select-toggle')));
    await tester.pumpAndSettle();
    expect(state.isOpen, false);
  });

  testWidgets('填充主题和错误颜色继承输入契约，表单只有一份错误', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: .new(vars: {Tokens.input: AndroidInputThemeData(filled: true)}),
          child: SizedBox(
            width: 280,
            child: Form(
              key: form,
              model: {'city': null},
              rules: {
                'city': [RequiredFormRule(message: '选择城市')],
              },
              child: FormItem(
                prop: 'city',
                child: Select<String>(key: key, options: options),
              ),
            ),
          ),
        ),
        brightness: .dark,
      ),
    );
    form.currentState!.validate();
    await tester.pumpAndSettle();
    expect(key.currentState!.validationError, '选择城市');
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '选择城市'), findsOneWidget);
    final style = tester.widget<Div>(frame(key.currentState!)).style!;
    expect(style.border!.borderBottom.borderColor, Div.of(tester.element(frame(key.currentState!))).error);
    expect(style.border!.borderTop.borderWidth, 0);
    expect(style.bgColor!.a, closeTo(.06, .001));
  });

  testWidgets('RTL 窄屏/键盘避让、双倍字号长列表定位末项，开合不丢输入根', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(320, 640);
    tester.view.padding = FakeViewPadding(top: 24);
    tester.view.viewInsets = FakeViewPadding(bottom: 180);
    addTearDown(tester.view.reset);
    final key = GlobalKey<SelectState<int>>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: MediaQueryData(
            size: Size(320, 640),
            padding: .only(top: 24),
            viewInsets: .only(bottom: 180),
            textScaler: TextScaler.linear(2),
          ),
          child: SizedBox(
            width: 240,
            child: Select<int>(
              key: key,
              searchable: true,
              options: [for (var i = 0; i < 100; i++) SelectOption(value: i, label: 'Item $i')],
            ),
          ),
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    final input = key.currentState!.searchInputKey.currentState;
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey(99)).hitTestable(), findsOneWidget);
    final surface = find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == AndroidShadow.menu);
    final bounds = tester.getRect(surface);
    expect(bounds.left, greaterThanOrEqualTo(8));
    expect(bounds.right, lessThanOrEqualTo(312));
    expect(bounds.top, greaterThanOrEqualTo(32));
    expect(bounds.bottom, lessThanOrEqualTo(452));
    expect(tester.getSize(find.byKey(ValueKey(99))).height, 72);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 99);
    expect(key.currentState!.searchInputKey.currentState, same(input));
    expect(tester.takeException(), isNull);
  });

  for (final direction in TextDirection.values) {
    testWidgets('$direction 多选持续检索：已选标签不是草稿，提交恢复候选，绑定、键盘与清空不抢输入法', (tester) async {
      final key = GlobalKey<SelectState<String>>();
      final model = ValueNotifier<List<String>>(['design', 'dev']);
      addTearDown(model.dispose);
      final queries = <String>[];
      final changes = <List<String>>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: 256,
            child: Select<String>.multi(
              key: key,
              modelValues: model,
              max: 3,
              searchable: true,
              clearable: true,
              onQueryChanged: queries.add,
              onValuesChanged: (values) => changes.add(List.of(values)),
              options: const [
                SelectOption(value: 'design', label: '产品设计'),
                SelectOption(value: 'dev', label: '研发'),
                SelectOption(value: 'test', label: '质量保证'),
                SelectOption(value: 'support', label: '用户支持', disabled: true),
                SelectOption(value: 'marketing', label: '市场推广'),
              ],
            ),
          ),
          brightness: .dark,
          direction: direction,
        ),
      );
      final state = key.currentState!;
      final input = state.searchInputKey.currentState!;
      expect(input.text, '产品设计, 研发');
      await tester.tap(find.byType(Input));
      await tester.pumpAndSettle();
      expect(input.text, isEmpty);
      expect(tester.widget<Input>(find.byType(Input)).placeholder, state.displayText);
      input.insertText('质');
      await tester.pumpAndSettle();
      expect(state.query, '质');
      expect(state.visibleOptions.single.value, 'test');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(state.isOpen, isTrue);
      expect(model.value, ['design', 'dev', 'test']);
      expect(state.visibleOptions, hasLength(5));
      expect(input.text, isEmpty);
      expect(state.displayText, '产品设计, 研发, 质量保证');
      expect(
        tester.widget<Input>(find.byType(Input)).placeholder,
        allOf(contains('产品设计'), contains('+2'), isNot(contains('研发'))),
      );
      expect(state.isOptionDisabled(state.visibleOptions.last), isTrue);
      expect(state.activeOption!.value, 'test');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(state.activeOption!.value, 'design');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(input.text, '产品设计, 研发, 质量保证');
      expect(state.isOpen, isFalse);
      await tester.tap(find.byKey(const ValueKey('select-toggle')));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: '研发', selection: TextSelection.collapsed(offset: 2)),
      );
      await tester.pumpAndSettle();
      expect(state.visibleOptions.single.value, 'dev');
      await tester.tap(row('dev'));
      await tester.pumpAndSettle();
      expect(model.value, ['design', 'test']);
      expect(state.query, isEmpty);
      input.insertText('市场');
      await tester.pumpAndSettle();
      expect(state.visibleOptions.single.value, 'marketing');
      await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == '清除选择'));
      await tester.pumpAndSettle();
      expect(model.value, isEmpty);
      expect(input.text, isEmpty);
      expect(state.isOpen, isTrue);
      expect(state.searchInputKey.currentState, same(input));
      expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(queries, ['质', '研发', '市场']);
      expect(changes, [
        ['design', 'dev', 'test'],
        ['design', 'test'],
        <String>[],
      ]);
    });
  }

  testWidgets('显式菜单可窄于触发器，最大高度包含外壳留白，RTL 贴齐右边并能定位末项', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: Select<int>(
            key: key,
            panelStyle: const .new(width: 180, maxHeight: 160),
            options: [for (var i = 0; i < 200; i++) SelectOption(value: i, label: 'Item $i')],
          ),
        ),
        direction: .rtl,
      ),
    );
    final state = key.currentState!;
    state.open();
    await tester.pumpAndSettle();
    final panel = find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == AndroidShadow.menu);
    final bounds = tester.getRect(panel);
    expect(bounds.size, const Size(180, 160));
    expect(bounds.right, tester.getRect(frame(state)).right);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    final last = tester.getRect(find.byKey(const ValueKey(199)));
    expect(last.bottom, lessThanOrEqualTo(bounds.bottom - 8));
    expect(last.top, greaterThanOrEqualTo(bounds.top + 8));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(state.value, 199);
    expect(state.isOpen, isFalse);
  });

  testWidgets('最窄搜索框和普通选择器给双倍字号保留正文，两侧动作不挤压光标且纵向居中', (tester) async {
    for (final direction in TextDirection.values) {
      for (final searchable in [true, false]) {
        final key = GlobalKey<SelectState<String>>();
        final model = ValueNotifier<String?>('a');
        addTearDown(model.dispose);
        await tester.pumpWidget(
          AndroidTestHost.build(
            MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 120,
                child: Select(key: key, options: options, modelValue: model, clearable: true, searchable: searchable),
              ),
            ),
            direction: direction,
          ),
        );
        await tester.pumpAndSettle();
        final box = tester.getRect(find.byKey(key));
        final clear = find.byWidgetPredicate((w) => w is IconButton && w.tooltip == '清除选择');
        final action = tester.getRect(clear);
        expect(box.size, const Size(120, 68));
        expect(action.center.dy, closeTo(box.center.dy, .01));
        expect(action.width, greaterThanOrEqualTo(32));
        // 12px 边距 + 至少一个完整 32px 字形；搜索版还需额外留出光标和插槽间距。
        final text = direction == .rtl ? box.right - action.right : action.left - box.left;
        expect(text, greaterThanOrEqualTo(searchable ? 50 : 44));
        if (searchable) {
          final first = find.byWidgetPredicate((w) => w is Div && w.child == 'A…');
          expect(first, findsOneWidget);
          expect(tester.getSize(first).width, greaterThan(0));
          final toggle = tester.getRect(find.byKey(const ValueKey('select-toggle')));
          expect(toggle.overlaps(action), isFalse);
          expect(toggle.center.dy, closeTo(box.center.dy, .01));
        }
        await tester.tap(clear);
        await tester.pumpAndSettle();
        expect(key.currentState!.value, isNull);
        expect(key.currentState!.isOpen, isFalse);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('禁用或切换只读立即收起菜单，不可修改；紧凑和错误描边沿用输入框设置', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    Widget scene({bool disabled = false, bool readOnly = false}) => AndroidTestHost.build(
      SizedBox(
        width: 280,
        child: Select(
          key: key,
          modelValue: model,
          options: options,
          searchable: true,
          clearable: true,
          style: const .new(vars: {Tokens.input: AndroidInputThemeData(compact: true, error: true)}),
          disabled: disabled,
          readOnly: readOnly,
        ),
      ),
    );
    for (final disabled in [false, true]) {
      await tester.pumpWidget(scene());
      await tester.pumpAndSettle();
      final state = key.currentState!;
      final editor = state.searchInputKey.currentState!;
      expect(tester.getSize(find.byKey(key)).height, 36);
      expect((tester.widget<Input>(find.byType(Input)).themeData as AndroidInputThemeData).error, isTrue);
      expect(tester.getSize(find.byKey(const ValueKey('select-toggle'))).width, 36);
      state.open();
      await tester.pumpAndSettle();
      editor.insertText('Be');
      await tester.pumpAndSettle();
      expect(state.visibleOptions.single.value, 'b');
      await tester.pumpWidget(scene(disabled: disabled, readOnly: !disabled));
      await tester.pumpAndSettle();
      expect(state.enabled, isFalse);
      expect(state.isOpen, isFalse);
      expect(state.query, isEmpty);
      expect(state.canClear, isFalse);
      expect(editor.text, 'Alpha');
      expect(state.triggerFocusNode.hasPrimaryFocus, !disabled);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(tester.widget<IconButton>(find.byKey(const ValueKey('select-toggle'))).disabled, isTrue);
      state
        ..open()
        ..choose('b')
        ..clear();
      await tester.pumpAndSettle();
      expect(state.isOpen, isFalse);
      expect(model.value, 'a');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('切换应用图标预设后，展开、选中和清除操作使用新图标', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    Widget scene(PlatformIcons icons) => AndroidTestHost.build(
      SizedBox(
        width: 280,
        child: Select(key: key, modelValue: model, options: options, searchable: true, clearable: true),
      ),
      components: TestIconPreset(icons),
    );
    const icons = _SelectIcons();
    final toggle = find.byKey(const ValueKey('select-toggle'));
    final clear = find.byWidgetPredicate((w) => w is IconButton && w.tooltip == '清除选择');
    final mark = find.byWidgetPredicate((w) => w is Div && w.child == icons.check);
    await tester.pumpWidget(scene(icons));
    expect(tester.widget<IconButton>(toggle).icon, icons.expand);
    expect(tester.widget<IconButton>(clear).icon, icons.close);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(toggle).icon, icons.collapse);
    expect(mark, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(const AndroidPlatformIcons()));
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(toggle).icon, Icons.arrow_drop_down);
    expect(tester.widget<IconButton>(clear).icon, Icons.close);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isTrue);
    expect(mark, findsNothing);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Icons.check), findsOneWidget);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('失焦长标签按真实视口省略，保持原文与单一语义，点首字立即检索并保留同一编辑根', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    const full = '产品设计, 研发, 质量保证';
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: SizedBox(
            width: 264,
            child: Select<String>.multi(
              key: key,
              values: const ['design', 'dev', 'test'],
              options: const [
                SelectOption(value: 'design', label: '产品设计'),
                SelectOption(value: 'dev', label: '研发'),
                SelectOption(value: 'test', label: '质量保证'),
              ],
              searchable: true,
              clearable: true,
            ),
          ),
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    await tester.pumpAndSettle();
    final state = key.currentState!;
    final editor = state.searchInputKey.currentState!;
    final summary = find.byWidgetPredicate((w) => w is Div && w.child is String && (w.child! as String).contains('+2'));
    void verifyLabel() {
      expect(editor.text, full);
      expect(state.displayText, full);
      expect(state.query, isEmpty);
      expect(state.searchInputKey.currentState, same(editor));
      expect(tester.widget<Div>(summary).child, contains('产品'));
      expect(tester.widget<Div>(summary).style!.textOverflow, TextOverflow.ellipsis);
      expect(tester.getSize(summary).width, lessThanOrEqualTo(164));
      final field = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
      expect(tester.getSemantics(field).value, full);
      expect(find.bySemanticsLabel(full), findsNothing);
    }

    verifyLabel();
    await tester.tapAt(tester.getTopRight(summary) + const Offset(-10, 12));
    await tester.pumpAndSettle();
    expect(state.isOpen, isTrue);
    expect(editor.text, isEmpty);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(summary, findsNothing);
    editor.insertText('研发');
    await tester.pumpAndSettle();
    expect(state.visibleOptions.single.value, 'dev');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    verifyLabel();
    state.triggerFocusNode.requestFocus();
    await tester.pumpAndSettle();
    expect(summary, findsNothing);
    expect(editor.text, full);
    editor.insertText('质');
    await tester.pumpAndSettle();
    expect(state.query, '质');
    expect(state.visibleOptions.single.value, 'test');
    expect(tester.takeException(), isNull);
  });
}
