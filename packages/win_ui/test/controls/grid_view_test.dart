import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder tile(int i) => find.byKey(ValueKey(i));

  testWidgets('业务索引重排后保留网格单元中的有状态内容和键盘激活项', (t) async {
    const mark = ValueKey('marker');
    int? activated;
    Widget frame(bool reverse) => WinStage.build(
      SizedBox(
        height: 224,
        child: WinGridView<int>(
          options: WinListSource<int>(
            itemCount: 6,
            itemAt: (i) => .new(value: reverse ? 5 - i : i),
            indexOfValue: (v) => reverse ? 5 - v : v,
          ),
          minItemWidth: 80,
          itemHeight: 64,
          selected: const {1},
          autofocus: true,
          onChanged: (_) {},
          onActivate: (v) => activated = v,
          itemBuilder: (_, item) =>
              item.value == 1 ? StatefulBuilder(key: mark, builder: (_, update) => const Text('记号')) : Text(item.text),
        ),
      ),
    );
    await t.pumpWidget(frame(false));
    await t.pumpAndSettle();
    final previous = t.state(find.byKey(mark));
    final before = t.getTopLeft(tile(1));
    await t.pumpWidget(frame(true));
    await t.pumpAndSettle();
    expect(t.state(find.byKey(mark)), same(previous));
    expect(t.getTopLeft(tile(1)).dy, greaterThan(before.dy));
    await t.sendKeyEvent(.enter);
    expect(activated, 1);
  });

  testWidgets('网格垂直键跳过同列禁用项，末行缺一格、范围选择和 RTL 水平方向', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final options = <SelectOption<int>>[for (int i = 0; i < 14; i++) .new(value: i, disabled: i == 4)];
    var selected = {0};
    int? opened;
    Widget frame({bool rtl = false}) => WinStage.build(
      StatefulBuilder(
        builder: (_, update) => SizedBox(
          height: 285,
          child: WinGridView<int>(
            focusNode: focus,
            options: options,
            selected: selected,
            mode: .extended,
            onChanged: (v) => update(() => selected = v),
            onActivate: (v) => opened = v,
            itemBuilder: (context, item) => Center(child: Text(item.text)),
            minItemWidth: 100,
            itemHeight: 52,
          ),
        ),
      ),
      width: 344,
      rtl: rtl,
    );
    await t.pumpWidget(frame());
    focus.requestFocus();
    await t.pumpAndSettle();
    expect(t.getTopLeft(tile(0)).dy, t.getTopLeft(tile(2)).dy);
    expect(t.getTopLeft(tile(3)).dy - t.getTopLeft(tile(0)).dy, 52);
    await t.sendKeyEvent(.arrowRight);
    await t.pump();
    expect(selected, {1});
    await t.sendKeyDownEvent(.shiftLeft);
    await t.sendKeyEvent(.arrowDown);
    await t.sendKeyUpEvent(.shiftLeft);
    await t.pumpAndSettle();
    expect(selected, {1, 2, 3, 5, 6, 7});
    await t.sendKeyEvent(.arrowDown);
    await t.sendKeyEvent(.arrowRight);
    await t.pump();
    expect(selected, {11});
    await t.sendKeyEvent(.arrowDown);
    await t.pumpAndSettle();
    expect(selected, {13});
    await t.pumpWidget(frame(rtl: true));
    await t.pumpAndSettle();
    expect(t.getTopLeft(tile(0)).dx, greaterThan(t.getTopLeft(tile(1)).dx));
    await t.sendKeyEvent(.arrowRight);
    await t.pumpAndSettle();
    expect(selected, {12});
    await t.sendKeyEvent(.enter);
    expect(opened, 12);
    await t.tap(tile(4));
    await t.pumpAndSettle();
    expect(selected, {12});
  });

  testWidgets('五千个网格项只挂载视口附近，End 与改变列数后选中项仍在屏内', (t) async {
    final items = List.generate(5000, (i) => SelectOption<int>(value: i, label: '项目$i'));
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final width = ValueNotifier(442.0);
    addTearDown(width.dispose);
    var selected = <int>{};
    var built = 0;
    await t.pumpWidget(
      WinStage.build(
        ValueListenableBuilder(
          valueListenable: width,
          builder: (context, w, _) => Center(
            child: SizedBox(
              width: w,
              height: 216,
              child: StatefulBuilder(
                builder: (_, update) => WinGridView<int>(
                  options: items,
                  selected: selected,
                  focusNode: focus,
                  minItemWidth: 100,
                  onChanged: (v) => update(() => selected = v),
                  itemBuilder: (_, item) {
                    built++;
                    return Text(item.text);
                  },
                ),
              ),
            ),
          ),
        ),
        width: 500,
      ),
    );
    focus.requestFocus();
    await t.pumpAndSettle();
    expect(built, lessThan(100));
    expect(tile(4999), findsNothing);
    await t.sendKeyEvent(.end);
    await t.pumpAndSettle();
    expect(selected, {4999});
    expect(tile(4999).hitTestable(), findsOne);
    expect(tile(0), findsNothing);
    width.value = 230;
    await t.pumpAndSettle();
    expect(tile(4999).hitTestable(), findsOne);
    expect(built, lessThan(250));
    await t.tap(tile(4998));
    await t.pumpAndSettle();
    expect(selected, {4998});
  });
}
