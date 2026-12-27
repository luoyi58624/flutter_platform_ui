import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  testWidgets('放大镜被限制在视口内，边缘的光标热点保持不动；不会吞掉点击或重建内容', (t) async {
    final on = ValueNotifier(true);
    addTearDown(on.dispose);
    var builds = 0, taps = 0;
    await t.pumpWidget(
      WinStage.build(
        ValueListenableBuilder(
          valueListenable: on,
          child: Builder(
            builder: (_) {
              builds++;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(width: 200, height: 128, child: Text('放大区域')),
              );
            },
          ),
          builder: (_, enabled, child) =>
              WinMagnifier(enabled: enabled, highlightPointer: enabled, lensSize: const Size(100, 60), child: child!),
        ),
        width: 200,
      ),
    );
    await t.pumpAndSettle();
    final rect = t.getRect(find.byType(WinMagnifier));
    final pointer = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: Offset.zero);
    await pointer.moveTo(rect.center);
    await t.pumpAndSettle();
    final lens = find.byType(RawMagnifier);
    expect(t.getRect(lens).center, rect.center);
    final corner = rect.bottomRight - const Offset(2, 2);
    await pointer.moveTo(corner);
    await t.pumpAndSettle();
    expect(rect.contains(t.getRect(lens).bottomRight), isTrue);
    expect(t.widget<RawMagnifier>(lens).focalPointOffset, (corner - t.getRect(lens).center) * .5);
    await pointer.down(corner);
    await pointer.up();
    await t.pumpAndSettle();
    expect(taps, 1);
    expect(builds, 1);
    on.value = false;
    await t.pumpAndSettle();
    expect(lens, findsNothing);
    expect(builds, 1);
    on.value = true;
    await t.pumpAndSettle();
    await pointer.moveTo(rect.topLeft + const Offset(10, 8));
    await t.pumpAndSettle();
    expect(lens, findsOne);
    await pointer.moveTo(Offset.zero);
    await t.pumpAndSettle();
    expect(lens, findsNothing);
  });

  testWidgets('修改插入光标预设保留输入焦点、草稿和组件自己的覆盖值', (t) async {
    final preset = ValueNotifier(const CaretStyle(width: 2, color: Color(0xff0000ff)));
    addTearDown(preset.dispose);
    await t.pumpWidget(
      WinStage.build(
        ValueListenableBuilder(
          valueListenable: preset,
          builder: (_, v, child) => ComponentProvider(
            components: WinComponents(caretStyle: v),
            child: child!,
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WinInput(placeholder: '输入文字'),
              WinInput(caretStyle: CaretStyle(width: 3)),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final field = find.byType(WinInput).first;
    final first = t.state<InputState>(field);
    final second = t.state<InputState>(find.byType(WinInput).last);
    await t.tap(field);
    await t.pumpAndSettle();
    t.testTextInput.enterText('草稿');
    await t.pumpAndSettle();
    expect(first.caretGeometry.value?.width, 2);
    final focus = FocusManager.instance.primaryFocus;
    preset.value = const CaretStyle(width: 6, color: Color(0xff00bb00));
    await t.pumpAndSettle();
    expect(first.caretGeometry.value?.width, 6);
    expect(t.state<InputState>(field), same(first));
    expect(FocusManager.instance.primaryFocus, same(focus));
    expect(first.text, '草稿');
    await t.tap(find.byType(WinInput).last);
    await t.pumpAndSettle();
    expect(second.caretGeometry.value?.width, 3);
  });
}
