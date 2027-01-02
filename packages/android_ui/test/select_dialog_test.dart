import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final panel = find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == AndroidShadow.menu);
  final save = find.byWidgetPredicate((w) => w is Button && w.child == '保存');
  final clear = find.byWidgetPredicate((w) => w is IconButton && w.tooltip == '清除选择');
  final last = find.byKey(const ValueKey(30));
  final options = [for (var i = 1; i <= 30; i++) SelectOption(value: i, label: i == 1 ? '滨江' : '活动室 $i')];

  Future<BuildContext> mount(WidgetTester tester) async {
    final origin = GlobalKey();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 760);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox.expand(key: origin),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    return origin.currentContext!;
  }

  for (final searchable in [false, true]) {
    testWidgets('多行标题下键盘、字号与锚点同步变化，菜单遮住保存时只选一次，Escape 返回触发器 searchable=$searchable', (tester) async {
      final context = await mount(tester);
      final key = GlobalKey<SelectState<int>>();
      final field = find.byKey(key);
      final shift = ValueNotifier<double>(0);
      addTearDown(shift.dispose);
      var saves = 0;
      final changes = <int?>[];
      final model = ValueNotifier<int?>(1);
      addTearDown(model.dispose);
      final result = AndroidDialogConfirm.show(
        context,
        title: '分配研发团队\n确认成员公开范围',
        confirmText: '保存',
        onConfirm: () {
          saves++;
          return false;
        },
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            const Input(placeholder: '活动名称'),
            ValueListenableBuilder(
              valueListenable: shift,
              builder: (_, s, _) => SizedBox(height: 20 + s),
            ),
            Select<int>(
              key: key,
              modelValue: model,
              options: options,
              searchable: searchable,
              clearable: true,
              onChanged: changes.add,
            ),
            const SizedBox(height: 22),
            const Input(placeholder: '备注'),
            const SizedBox(height: 160),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final state = key.currentState!;
      final input = state.searchInputKey.currentState;
      final body = find.ancestor(of: field, matching: find.byType(Scroll)).first;
      const vertical = Size(320, 760), horizontal = Size(760, 320);
      Future<void> resize(Size size, double ime, double scale) async {
        tester.view.physicalSize = size;
        tester.view.viewInsets = FakeViewPadding(bottom: ime);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 3),
        );
        final anchor = tester.getRect(field), menu = tester.getRect(panel), clip = tester.getRect(body);
        expect(menu.overlaps(anchor), isFalse);
        expect(anchor.top, greaterThanOrEqualTo(clip.top - .01));
        expect(anchor.bottom, lessThanOrEqualTo(clip.bottom + .01));
        expect(menu.top, greaterThanOrEqualTo(8));
        expect(menu.bottom, lessThanOrEqualTo(size.height - ime - 8));
        expect(tester.getTopLeft(last).dy, greaterThanOrEqualTo(menu.top));
        expect(tester.getBottomRight(last).dy, lessThanOrEqualTo(menu.bottom));
        expect(last.hitTestable(), findsOneWidget);
        expect(clear.hitTestable(), findsOneWidget);
        expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
        expect(state.searchInputKey.currentState, same(input));
      }

      await tester.tapAt(tester.getCenter(field) + const Offset(48, 0));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      await resize(vertical, 380, 1.5);
      await resize(vertical, 432, 2);
      await resize(horizontal, 154, 1.5);
      await resize(horizontal, 180, 1.5);
      final point = tester.getCenter(save);
      expect(tester.getRect(last).contains(point), isTrue);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(changes, [30]);
      expect(saves, 0);
      expect(state.isOpen, isFalse);
      expect(save.hitTestable(), findsOneWidget);

      await tester.tapAt(tester.getCenter(field) + const Offset(48, 0));
      await tester.pumpAndSettle();
      await resize(vertical, 380, 1.5);
      shift.value = 100;
      await tester.pumpAndSettle();
      expect(tester.getRect(panel).bottom, closeTo(tester.getRect(field).top, .01));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
      expect(field.hitTestable(), findsOneWidget);
      expect(changes, [30]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await result, isFalse);
    });
  }

  testWidgets('字号与键盘同帧变化时直接按下高亮项，跨帧松手仍命中屏幕上的业务值', (tester) async {
    final context = await mount(tester);
    final key = GlobalKey<SelectState<int>>();
    final changes = <int?>[];
    final result = AndroidDialogConfirm.show(
      context,
      title: '团队成员\n选择活动地点',
      child: Select<int>(key: key, options: options, onChanged: changes.add),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 380);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    await tester.pump();
    expect(last.hitTestable(), findsOneWidget);
    final touch = await tester.startGesture(tester.getCenter(last));
    await tester.pump(const Duration(milliseconds: 16));
    await touch.up();
    await tester.pumpAndSettle();
    expect(changes, [30]);
    expect(key.currentState!.isOpen, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await result, isFalse);
  });

  testWidgets('业务面板保留自定留白，不满一行时仍可点选当前项', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    const padding = EdgeInsets.symmetric(vertical: 10);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 240,
          child: Select<int>(
            key: key,
            options: options,
            panelStyle: const .new(maxHeight: 48, padding: padding),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(panel).style!.padding, padding);
    expect(tester.getCenter(last), tester.getCenter(panel));
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 30);
  });
}
