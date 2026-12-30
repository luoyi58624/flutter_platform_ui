import 'package:core_widgets/base_widgets.dart' show Scaffold;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart';

import 'support/evidence.dart';

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  final name = find.byType(AndroidInput).first;
  final notes = find.byType(AndroidInput).last;
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final error = label('请输入姓名');
  final submit = label('提交');

  Future<void> open(WidgetTester t) async {
    await Evidence.mount(
      t,
      GalleryApp(initialPage: Exhibit.named('form'), initialDark: true, initialRtl: true),
      const Size(320, 680),
      scale: 1.6,
    );
  }

  Future<void> press(WidgetTester t, Finder field) async {
    await Scroll.reveal(t.element(field));
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(field), kind: PointerDeviceKind.mouse);
    await t.pump();
  }

  Future<void> key(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  for (final early in [true, false]) {
    testWidgets('RTL 首错：${early ? '错误动画中' : '布局稳定后'}拉起键盘再放大转向，逐帧仍可编辑', (t) async {
      await open(t);
      final input = t.state<InputState>(name);
      await press(t, submit);
      if (!early) await t.pumpAndSettle();
      final focus = FocusManager.instance.primaryFocus;
      final top = t.getBottomLeft(find.byType(AndroidAppBar)).dy;

      Future<void> inset(double bottom) async {
        t.view.viewInsets = FakeViewPadding(bottom: bottom);
        await t.pump(const Duration(milliseconds: 16));
        final end = t.view.physicalSize.height - bottom;
        expect(t.state<InputState>(name), same(input));
        expect(input.focused, isTrue);
        expect(FocusManager.instance.primaryFocus, same(focus));
        expect(t.testTextInput.hasAnyClients, isTrue);
        expect(name.hitTestable(), findsOneWidget);
        expect(t.getTopLeft(name).dy, greaterThanOrEqualTo(top - .01));
        expect(t.getBottomRight(name).dy, lessThanOrEqualTo(end));
        // 两倍字横屏仅余 102 高：优先露出整个输入区，末尾槽允许裁去行距。
        expect(t.getCenter(error).dy, lessThan(end));
        if (end - top >= 110) expect(t.getBottomRight(error).dy, lessThanOrEqualTo(end + .01));
      }

      for (final height in [30.0, 80.0, 120.0, 170.0, 220.0, 280.0, 320.0, 365.0, 380.0, 400.0]) {
        await inset(height);
      }
      await t.pumpAndSettle();
      expect(t.getBottomRight(error).dy, lessThanOrEqualTo(280));
      t.view.physicalSize = const Size(760, 320);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      await inset(154);
      await t.pumpAndSettle();
      expect(t.getBottomRight(name).dy, lessThanOrEqualTo(166));
      for (final height in [140.0, 120.0, 85.0, 45.0, 25.0, 0.0]) {
        await inset(height);
      }
      t.view.physicalSize = const Size(320, 680);
      await inset(0);
      await t.pumpAndSettle();
      t.testTextInput.enterText('安然');
      await t.pumpAndSettle();
      expect(error, findsNothing);
      expect(input.text, '安然');
      expect(t.takeException(), isNull);
    }, variant: windows);
  }

  testWidgets('同一表单跨页签：保留隐藏页校验，缩短外层视口时优先展示当前页输入框和错误', (t) async {
    final tabs = ValueNotifier<int?>(0);
    final outer = GlobalKey<ScrollState>(), first = GlobalKey<ScrollState>(), second = GlobalKey<ScrollState>();
    addTearDown(tabs.dispose);
    final form = GlobalKey<AndroidFormState>();
    Widget pane(String prop, GlobalKey<ScrollState> scroll) => SizedBox(
      height: 243,
      child: Scroll(
        key: scroll,
        children: [
          Column(
            children: [
              const SizedBox(height: 336),
              AndroidFormItem(
                prop: prop,
                label: '$prop组姓名',
                child: AndroidInput(key: Key(prop)),
              ),
              const SizedBox(height: 255),
            ],
          ),
        ],
      ),
    );
    final body = Scroll(
      key: outer,
      children: [
        Column(
          children: [
            const SizedBox(height: 298),
            AndroidForm(
              key: form,
              labelPosition: .top,
              model: <String, dynamic>{'甲': null, '乙': null},
              rules: const {
                '甲': [RequiredFormRule(message: '请补充甲组姓名')],
                '乙': [RequiredFormRule(message: '请确认乙组姓名')],
              },
              child: AndroidTabs<int>(
                modelValue: tabs,
                tabs: [
                  TabItem(value: 0, label: '甲组', child: pane('甲', first)),
                  TabItem(value: 1, label: '乙组', child: pane('乙', second)),
                ],
              ),
            ),
            const SizedBox(height: 540),
          ],
        ),
      ],
    );
    await Evidence.mount(
      t,
      WidgetsApp(
        color: const Color(0xfffefefe),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (_, navigator) => Directionality(
          textDirection: .rtl,
          child: ComponentProvider(components: const AndroidComponents(), child: navigator!),
        ),
        home: Scaffold(body: body),
      ),
      const Size(360, 620),
      scale: 1.5,
    );
    outer.currentState!.jumpTo(63);
    tabs.value = 1;
    await t.pumpAndSettle();
    expect(form.currentState!.submit(), isFalse);
    await t.pumpAndSettle();
    final current = find.byKey(const Key('乙'));
    final message = label('请确认乙组姓名');
    expect(form.currentState!.errorMessages.keys, unorderedEquals(['甲', '乙']));
    expect(t.getSemantics(message).flagsCollection.isLiveRegion, isTrue);
    expect(first.currentState!.offset, 0);
    expect(second.currentState!.offset, greaterThan(0));
    expect(t.state<InputState>(current).focused, isTrue);
    // 内层仍有 243 高，外层只剩 100，完整标签 + 控件 + 错误放不下。
    t.view.viewInsets = const FakeViewPadding(bottom: 520);
    await t.pumpAndSettle();
    expect(tabs.value, 1);
    expect(first.currentState!.offset, 0);
    expect(current.hitTestable(), findsOneWidget);
    expect(t.getTopLeft(current).dy, greaterThanOrEqualTo(-.01));
    expect(t.getBottomRight(message).dy, lessThanOrEqualTo(100.01));
    t.testTextInput.enterText('孟诚');
    await t.pumpAndSettle();
    expect(form.currentState!.formData, {'甲': null, '乙': '孟诚'});
    expect(form.currentState!.errorMessages.keys, ['甲']);
    expect(t.takeException(), isNull);
  }, variant: windows);

  testWidgets('只播报首错；退出动画不读旧值，键盘提交后空格修正单选，再 Tab 多选', (t) async {
    await open(t);
    await press(t, submit);
    await t.pumpAndSettle();
    final live = find.semantics.byPredicate((node) => node.flagsCollection.isLiveRegion);
    expect(live, findsOneWidget);
    expect(t.getSemantics(error).flagsCollection.isLiveRegion, isTrue);
    t.testTextInput.enterText('安然');
    await t.pump();
    expect(error, findsOneWidget, reason: '提示文字仍在播放淡出动画');
    expect(find.bySemanticsLabel('请输入姓名'), findsNothing);
    await press(t, notes);
    await key(t, LogicalKeyboardKey.tab);
    await key(t, LogicalKeyboardKey.enter);
    final form = t.state<AndroidFormState>(find.byType(AndroidForm));
    expect(form.formData['attendance'], isNull);
    expect(t.getSemantics(label('请选择参与方式')).flagsCollection.isLiveRegion, isTrue);
    expect(live, findsOneWidget);
    expect(label('线上').hitTestable(), findsOneWidget);
    expect(t.testTextInput.hasAnyClients, isFalse);
    await key(t, LogicalKeyboardKey.space);
    expect(form.formData['attendance'], '线上');
    await key(t, LogicalKeyboardKey.tab);
    await key(t, LogicalKeyboardKey.space);
    expect(form.formData['topics'], ['设计']);
    expect(form.errorMessages, isEmpty);
    expect(t.takeException(), isNull);
  }, variant: windows);

  testWidgets('首错未修正，鼠标主动转到备注后，后续转向不抢焦点和滚动', (t) async {
    await open(t);
    await press(t, submit);
    await t.pumpAndSettle();
    expect(t.state<InputState>(name).focused, isTrue);
    await press(t, notes);
    await t.pumpAndSettle();
    expect(t.state<InputState>(notes).focused, isTrue);
    t.view.viewInsets = const FakeViewPadding(bottom: 350);
    await t.pumpAndSettle();
    expect(name.hitTestable(), findsNothing);
    expect(t.state<InputState>(notes).focused, isTrue);
    expect(notes.hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  }, variant: windows);
}
