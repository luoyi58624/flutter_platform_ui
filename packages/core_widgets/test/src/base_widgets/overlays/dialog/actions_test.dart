import 'dart:async';

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  const home = SizedBox.expand(key: ValueKey('home'));
  final key = GlobalKey<DialogActionsState>();

  Future<(BuildContext, Future<bool?>)> open(
    WidgetTester tester, {
    DialogActionCallback? onConfirm,
    DialogActionCallback? onCancel,
  }) async {
    await tester.pumpWidget(const ElTestApp(home: home));
    final context = tester.element(find.byWidget(home));
    final result = Dialog.show<bool>(
      context,
      builder: (_) => DialogActions(
        key: key,
        onConfirm: onConfirm,
        onCancel: onCancel,
        builder: (_, actions) => Builder(
          builder: (context) {
            expect(DialogActions.of(context), same(actions));
            return SizedBox(width: 100, height: 100);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (context, result);
  }

  testWidgets('异步确认显示唯一状态，拦截重复提交和用户关闭，返回 true', (tester) async {
    var calls = 0;
    final pending = Completer<bool>();
    final (_, result) = await open(
      tester,
      onConfirm: () {
        calls++;
        return pending.future;
      },
    );
    final state = key.currentState!;
    final run = state.confirm();
    await state.confirm();
    await state.cancel();
    await tester.pump();
    expect(calls, 1);
    expect(state.confirming, isTrue);
    expect(state.cancelling, isFalse);
    await tester.tapAt(Offset(10, 10));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(key.currentState, state);
    pending.complete(true);
    await run;
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });

  testWidgets('取消支持异步否决，异常后复原，后续取消正常返回 false', (tester) async {
    var count = 0;
    final (_, result) = await open(
      tester,
      onCancel: () async {
        count++;
        if (count == 1) return false;
        if (count == 2) throw StateError('retry');
        return true;
      },
    );
    final state = key.currentState!;
    await state.cancel();
    await tester.pump();
    expect(state.busy, isFalse);
    expect(key.currentState, state);
    await expectLater(state.cancel(), throwsStateError);
    await tester.pump();
    expect(state.busy, isFalse);
    await state.cancel();
    await tester.pumpAndSettle();
    expect(await result, isFalse);
  });

  testWidgets('调用处省略路由泛型仍能共享操作和返回布尔结果', (tester) async {
    await tester.pumpWidget(const ElTestApp(home: home));
    final result = Dialog.show(
      tester.element(find.byWidget(home)),
      builder: (_) => DialogActions(key: key, builder: (_, _) => SizedBox(width: 100, height: 100)),
    );
    await tester.pumpAndSettle();
    await key.currentState!.confirm();
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });

  testWidgets('强制关闭或叠加另一条路由后异步完成，不误关新路由且不更新销毁状态', (tester) async {
    for (final force in [true, false]) {
      final pending = Completer<bool>();
      final (context, result) = await open(tester, onConfirm: () => pending.future);
      final run = key.currentState!.confirm();
      await tester.pump();
      if (force) Navigator.of(context).pop();
      final other = Dialog.show<int>(context, builder: (_) => SizedBox(key: ValueKey('other'), width: 80, height: 80));
      await tester.pumpAndSettle();
      pending.complete(true);
      await run;
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('other')), findsOneWidget);
      Navigator.of(context).pop(4);
      await tester.pumpAndSettle();
      expect(await other, 4);
      if (!force) Navigator.of(context).pop();
      await tester.pumpAndSettle();
      expect(await result, isNull);
      expect(tester.takeException(), isNull);
    }
  });
}
