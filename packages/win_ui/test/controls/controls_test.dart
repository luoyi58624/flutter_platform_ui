import 'dart:async';
import 'dart:ui' as ui;

import 'package:core_widgets/base_widgets.dart' as base show Checkbox, Radio, Switch;
import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';
import 'package:win_ui/src/components/basic/button/index.dart' show WinButtonState;

void main() {
  final clearButton = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '清除');
  Widget host(Widget child, {bool aero = false, Brightness brightness = .light, TextDirection direction = .ltr}) {
    Components.instance = WinComponents(win7: aero);
    return ThemeModeProvider(
      data: .new(brightness: brightness),
      child: App(
        child: WidgetsApp(
          debugShowCheckedModeBanner: false,
          color: const Color(0xffffffff),
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          builder: (_, navigator) => Directionality(textDirection: direction, child: navigator!),
          home: Center(child: child),
        ),
      ),
    );
  }

  for (final aero in [true, false]) {
    testWidgets('Windows ${aero ? 7 : 10} 按钮保持对话框几何、鼠标态与键盘激活', (tester) async {
      var count = 0;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Widget page(bool disabled) => host(
        Button(focusNode: focus, disabled: disabled, onTap: (_) => count++, child: '确定'),
        aero: aero,
      );
      await tester.pumpWidget(page(false));
      await tester.pumpAndSettle();
      final button = find.descendant(
        of: find.byType(Button),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
      );
      expect(tester.state(find.byType(Button)), isA<WinButtonState>());
      final rect = tester.getRect(button);
      expect(rect.size, const Size(92, 24));
      final render = tester.renderObject<RenderDiv>(button);
      final normal = render.committedResolvedStyle.box;
      expect(normal.gradient != null, aero);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(rect.center);
      await tester.pumpAndSettle();
      final hover = render.committedResolvedStyle.box;
      expect(hover.border!.borderTop.borderColor, isNot(normal.border!.borderTop.borderColor));
      await mouse.down(rect.center);
      await tester.pumpAndSettle();
      final pressed = render.committedResolvedStyle.box;
      expect(pressed.gradient ?? pressed.bgColor, isNot(hover.gradient ?? hover.bgColor));
      expect(tester.getRect(button), rect);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(count, 1);
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(count, 2);
      await tester.pumpWidget(page(true));
      await tester.pumpAndSettle();
      expect(tester.renderObject<RenderDiv>(button).semantics!.properties.onTap, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(count, 2);
    });
  }

  testWidgets('主按钮占满局部宽度，Tab 显示轮廓，按回车只触发一次', (tester) async {
    var count = 0;
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 176,
          child: Button(type: .primary, block: true, onTap: (_) => count++, child: '应用'),
        ),
      ),
    );
    final button = find.descendant(
      of: find.byType(Button),
      matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
    );
    expect(tester.getSize(button), const Size(176, 24));
    final render = tester.renderObject<RenderDiv>(button);
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xff0078d4));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(render.committedResolvedStyle.box.outline?.outlineWidth, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(count, 1);
  });

  testWidgets('错误提示、大字与只读多行编辑同时生效', (tester) async {
    await tester.pumpWidget(
      host(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 240,
            child: Input.textarea(
              minLine: 2,
              maxLine: 2,
              value: '草稿',
              readOnly: true,
              themeData: WinInputThemeData(clearable: true, error: true),
            ),
          ),
        ),
        brightness: .dark,
        aero: true,
      ),
    );
    final frame = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
    expect(tester.getSize(frame), const Size(240, 88));
    expect(tester.widget<Div>(frame).style!.border!.borderTop.borderColor, const Color(0xffff9999));
    expect(clearButton, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换外观与明暗保留编辑、撤销和焦点，清除按钮不触发正文点击', (tester) async {
    final key = GlobalKey<InputState>();
    final focus = FocusNode();
    final model = ValueNotifier('abc');
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    var clears = 0;
    var presses = 0;
    Widget page({bool aero = false, bool readOnly = false}) => host(
      SizedBox(
        width: 220,
        child: Input(
          key: key,
          focusNode: focus,
          modelValue: model,
          themeData: WinInputThemeData(clearable: true),
          readOnly: readOnly,
          onClear: () => clears++,
          onPressed: (_) => presses++,
        ),
      ),
      aero: aero,
      brightness: aero ? .light : .dark,
    );
    await tester.pumpWidget(page(aero: true));
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Input)), const Size(220, 24));
    final editor = key.currentState!;
    editor.setSelection(const TextSelection(baseOffset: 0, extentOffset: 2));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(key.currentState, same(editor));
    expect(editor.selection, const TextSelection(baseOffset: 0, extentOffset: 2));
    final clear = clearButton;
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect((clears, presses), (1, 0));
    expect(model.value, isEmpty);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(editor.undo(), isTrue);
    await tester.pumpAndSettle();
    expect(model.value, 'abc');
    await tester.pumpWidget(page(readOnly: true));
    expect(clear, findsNothing);
  });

  for (final aero in [true, false]) {
    testWidgets('Win${aero ? 7 : 10} 全选后 Tab 清除：退格不删正文、操作不提交，撤销还原，禁用不重连', (t) async {
      const value = '项目计划书.docx';
      final model = ValueNotifier(value);
      final focus = FocusNode();
      final editor = GlobalKey<InputState>();
      final changes = <String>[];
      final submitted = <String>[];
      var clears = 0;
      addTearDown(model.dispose);
      addTearDown(focus.dispose);
      Widget page({bool disabled = false}) => host(
        SizedBox(
          width: 160,
          child: Input(
            key: editor,
            focusNode: focus,
            modelValue: model,
            disabled: disabled,
            themeData: WinInputThemeData(clearable: true),
            onChanged: changes.add,
            onSubmitted: submitted.add,
            onClear: () => clears++,
          ),
        ),
        aero: aero,
        brightness: aero ? .light : .dark,
      );
      Future<void> control(LogicalKeyboardKey key) async {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(key);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await t.pumpAndSettle();
      }

      await t.pumpWidget(page());
      focus.requestFocus();
      await t.pumpAndSettle();
      await control(LogicalKeyboardKey.keyA);
      final selection = editor.currentState!.selection;
      expect(selection.textInside(value), value);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      expect(focus.hasPrimaryFocus, isFalse);
      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await t.sendKeyEvent(LogicalKeyboardKey.delete);
      await t.pumpAndSettle();
      expect(editor.currentState!.selection, selection);
      expect(model.value, value);
      expect(changes, isEmpty);
      await t.sendKeyEvent(aero ? LogicalKeyboardKey.enter : LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(clears, 1);
      expect(changes, ['']);
      expect(submitted, isEmpty);
      expect(model.value, isEmpty);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(t.testTextInput.hasAnyClients, isTrue);
      await control(LogicalKeyboardKey.keyZ);
      expect(model.value, value);
      expect(focus.hasPrimaryFocus, isTrue);
      await t.pumpWidget(page(disabled: true));
      await t.pumpAndSettle();
      await t.tapAt(t.getTopRight(find.byType(Input)) + const Offset(-11, 12));
      await t.pumpAndSettle();
      expect(clearButton, findsNothing);
      expect(focus.hasFocus, isFalse);
      expect(t.testTextInput.hasAnyClients, isFalse);
      expect(model.value, value);
      expect(clears, 1);
    });

    testWidgets('Win${aero ? 7 : 10} 窄输入框前后缀与清除键独立，聚焦时首帧不跳位', (t) async {
      final focus = FocusNode();
      final model = ValueNotifier('123');
      addTearDown(focus.dispose);
      addTearDown(model.dispose);
      const prefix = Key('prefix'), suffix = Key('suffix');
      final start = find.byKey(prefix), end = find.byKey(suffix);
      final clear = clearButton;
      var clears = 0;
      Widget page(double width) => host(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.75)),
          child: SizedBox(
            width: width,
            child: Input(
              focusNode: focus,
              modelValue: model,
              themeData: WinInputThemeData(
                clearable: true,
                prefix: const SizedBox.square(key: prefix, dimension: 22),
                suffix: const SizedBox(key: suffix, width: 38, height: 18),
              ),
              onClear: () => clears++,
            ),
          ),
        ),
        aero: aero,
        direction: aero ? .rtl : .ltr,
      );
      await t.pumpWidget(page(280));
      final initial = (t.getRect(start), t.getRect(end));
      focus.requestFocus();
      await t.pumpAndSettle();
      expect((t.getRect(start), t.getRect(end)), initial);
      for (final width in [120.0, 96.0, 76.0]) {
        await t.pumpWidget(page(width));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final left = t.getRect(start);
        final right = t.getRect(end);
        final action = t.getRect(clear);
        expect(action.size, const Size.square(22));
        expect(clear.hitTestable(), findsOneWidget);
        expect(aero ? right.right <= action.left : right.left >= action.right, isTrue);
        expect(aero ? left.left - action.right : action.left - left.right, greaterThanOrEqualTo(width * .45));
        expect(focus.hasPrimaryFocus, isTrue);
      }
      await t.tap(clear);
      await t.pumpAndSettle();
      expect((model.value, clears), ('', 1));
      expect(focus.hasPrimaryFocus, isTrue);
      expect(clear, findsNothing);
    });
  }

  testWidgets('加高的单行搜索框将前后缀和清除键垂直居中，清除后不跳位', (t) async {
    const prefix = Key('search'), suffix = Key('voice');
    final model = ValueNotifier('task');
    addTearDown(model.dispose);
    await t.pumpWidget(
      host(
        SizedBox(
          width: 340,
          child: Input(
            modelValue: model,
            themeData: const WinInputThemeData(
              clearable: true,
              prefix: WinIcon(WinSymbol.search, key: prefix, size: 19),
              suffix: WinIcon(WinSymbol.help, key: suffix),
            ),
            style: const .new(height: 42, fontSize: 15, padding: .symmetric(horizontal: 13)),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final y = t.getCenter(find.byType(Input)).dy;
    final clear = clearButton;
    for (final part in [find.byKey(prefix), find.byKey(suffix), clear]) {
      expect(t.getCenter(part).dy, closeTo(y, 1));
    }
    await t.tap(clear);
    await t.pumpAndSettle();
    expect(clear, findsNothing);
    expect(t.getCenter(find.byKey(prefix)).dy, closeTo(y, 1));
  });

  testWidgets('自定义面板和深色字号影响正文、提示与首行清除键；显式颜色仍优先', (t) async {
    const ink = Color(0xff556677);
    await t.pumpWidget(
      host(
        const Input.textarea(
          minLine: 2,
          maxLine: 2,
          themeData: WinInputThemeData(clearable: true),
          value: '测试\n文本',
          style: Style(width: 200, onDark: Style(color: ink, fontSize: 20, lineHeight: 1.5)),
        ),
        brightness: .dark,
      ),
    );
    final field = t.getRect(find.byType(Input));
    expect(field.height, 68);
    expect(t.getCenter(clearButton).dy - field.top, 19);
    final frame = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
    expect(t.widget<Div>(frame).style!.onDark!.color, ink);
  });

  testWidgets('真实像素：白底半像素位置仍有清晰边框，自定义深色和中灰面板的文字与提示均可读', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const key = Key('input-pixels');
    for (final fill in [const Color(0xffffffff), const Color(0xff252525), const Color(0xff888888)]) {
      final style = Style(bgColor: fill, fontSize: 16, lineHeight: 1.25);
      await t.pumpWidget(
        host(
          RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xffffffff),
              // 截图自身原点为整数；奇数高的内部区域使输入框落在半像素上。
              child: Container(
                height: 82,
                padding: const EdgeInsets.only(top: 1),
                width: 220,
                child: Column(
                  mainAxisSize: .min,
                  mainAxisAlignment: .center,
                  spacing: 8,
                  children: [
                    Input(value: 'HHHH', themeData: WinInputThemeData(clearable: true), style: style),
                    Input(placeholder: 'HHHH', style: style),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final origin = boundary.globalToLocal(t.getTopLeft(find.byType(Input).first));
      final clear = boundary.globalToLocal(t.getCenter(clearButton));
      final scores = await t.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          double contrast(int x, int y) {
            final index = (y * image.width + x) * 4;
            final pixel = Color.fromARGB(
              255,
              bytes.getUint8(index),
              bytes.getUint8(index + 1),
              bytes.getUint8(index + 2),
            );
            final a = pixel.computeLuminance() + .05, b = fill.computeLuminance() + .05;
            return a > b ? a / b : b / a;
          }

          double best(int x, int y, int width, int height) {
            var high = 1.0;
            for (var i = x; i < x + width; i++) {
              for (var j = y; j < y + height; j++) {
                final score = contrast(i, j);
                if (score > high) high = score;
              }
            }
            return high;
          }

          final y = origin.dy.floor();
          return (
            best(112, y, 1, 2),
            best(5, y + 3, 68, 18),
            best(5, y + 35, 68, 18),
            best(clear.dx.floor() - 6, clear.dy.floor() - 6, 12, 12),
          );
        } finally {
          image.dispose();
        }
      });
      expect(scores!.$1, greaterThanOrEqualTo(3), reason: '$fill 边框 $scores');
      expect(scores.$2, greaterThanOrEqualTo(4.5), reason: '$fill 正文 $scores');
      expect(scores.$3, greaterThanOrEqualTo(4.5), reason: '$fill 提示 $scores');
      expect(scores.$4, greaterThanOrEqualTo(3), reason: '$fill 清除图标 $scores');
    }
  });

  testWidgets('复选与单选复用基础控件，RTL 长标签可以点击、半选只请求确认', (tester) async {
    final checks = <bool>[];
    final radio = ValueNotifier(false);
    addTearDown(radio.dispose);
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 132,
          child: Column(
            mainAxisSize: .min,
            children: [
              Checkbox.toggle(label: '接收更新和可选的每周摘要', indeterminate: true, onChanged: checks.add),
              Radio.toggle(toggleable: false, label: '选中项', modelValue: radio),
            ],
          ),
        ),
        direction: .rtl,
        aero: true,
      ),
    );
    expect(find.byType(base.Checkbox), findsOneWidget);
    expect(find.byType(base.Radio), findsOneWidget);
    // 文本本身不接收事件；验证点击文本所在坐标，由外层复选框响应。
    final label = find.byWidgetPredicate((w) => w is Div && w.child == '接收更新和可选的每周摘要');
    await tester.tapAt(tester.getCenter(label));
    await tester.pumpAndSettle();
    expect(checks, [true]);
    await tester.tap(find.byType(Radio));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Radio));
    await tester.pumpAndSettle();
    expect(radio.value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('开关异步提交不重入且只有成功后才移动，RTL 选中端在左', (tester) async {
    final pending = Completer<void>();
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    var calls = 0;
    await tester.pumpWidget(
      host(
        Switch(
          modelValue: model,
          onChanged: (_) {
            calls++;
            return pending.future;
          },
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    final toggle = find.byType(base.Switch);
    final thumb = find.byWidgetPredicate((w) => w is Div && w.style?.height == 14 && w.style?.width == 14);
    final start = tester.getCenter(thumb);
    await tester.tap(toggle);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    expect(calls, 1);
    expect(model.value, isFalse);
    expect(tester.getCenter(thumb), start);
    pending.complete();
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    expect(tester.getCenter(thumb).dx, lessThan(start.dx));
  });

  for (final aero in [false, true]) {
    testWidgets('Win${aero ? 7 : 10} 展示行不占 Tab 落点，已选行的键盘焦点与选择边框分开', (tester) async {
      final start = FocusNode();
      addTearDown(start.dispose);
      var calls = 0;
      await tester.pumpWidget(
        host(
          Column(
            children: [
              Input(focusNode: start),
              const ListTile(title: '仅显示说明'),
              ListTile(title: '选中文件', selected: true, onTap: (_) => calls++),
              ListTile(title: '其他文件', onTap: (_) {}),
            ],
          ),
          aero: aero,
        ),
      );
      final row = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.selected == true);
      final render = tester.renderObject<RenderDiv>(row);
      start.requestFocus();
      await tester.pumpAndSettle();
      final selected = render.committedResolvedStyle.box;
      expect(selected.outline, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final focused = render.committedResolvedStyle.box;
      expect(focused.outline?.outlineOffset, lessThan(-1));
      expect(focused.outline?.outlineColor, isNot(focused.border?.borderTop.borderColor));
      expect(focused.bgColor, selected.bgColor);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(render.committedResolvedStyle.box.outline, isNull);
    });

    testWidgets('Win${aero ? 7 : 10} 列表区分悬停、按下与选择；保留键盘激活和禁用语义', (tester) async {
      var calls = 0;
      Widget scene({bool selected = false, bool disabled = false}) => host(
        SizedBox(
          width: 252,
          child: ListTile(title: '会议记录', selected: selected, disabled: disabled, onTap: (_) => calls++),
        ),
        aero: aero,
      );
      await tester.pumpWidget(scene());
      final row = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
      final rect = tester.getRect(row);
      final render = tester.renderObject<RenderDiv>(row);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(rect.center);
      await tester.pumpAndSettle();
      final hover = render.committedResolvedStyle.box;
      await mouse.down(rect.center);
      await tester.pumpAndSettle();
      final pressed = render.committedResolvedStyle.box;
      expect(pressed.bgColor, isNot(hover.bgColor));
      expect(pressed.gradient != null, aero);
      expect(calls, 0);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(calls, 1);
      await tester.pumpWidget(scene(selected: true));
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(row).semantics!.properties.selected, true);
      expect(render.committedResolvedStyle.box.bgColor, isNot(pressed.bgColor));
      expect(tester.getRect(row), rect);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls, 2);
      await tester.pumpWidget(scene(disabled: true));
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(row).semantics!.properties.onTap, isNull);
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(calls, 2);
    });
  }
}
