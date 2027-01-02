import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final controls = find.descendant(
    of: find.byWidgetPredicate((w) => w is Checkbox),
    matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
  );
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  testWidgets('M2 和 M3 切到自绘复选框保留焦点，不套标记热区或波纹', (tester) async {
    for (final version in AndroidVersion.values) {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final changes = <bool>[];
      final key = ValueKey(version);
      Widget host(Checkbox child) => AndroidTestHost.build(child, components: .new(version: version));
      await tester.pumpWidget(host(.toggle(key: key, focusNode: focus)));
      focus.requestFocus();
      await tester.pump();
      final box = Checkbox.rawToggle(
        key: key,
        focusNode: focus,
        onChanged: changes.add,
        builder: (_, _) => const SizedBox(width: 17, height: 13),
      );
      await tester.pumpWidget(host(box));
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.getSize(controls), const Size(17, 13));
      final press = await tester.startGesture(tester.getCenter(controls));
      await tester.pump();
      expect(find.descendant(of: find.byWidget(box), matching: find.byType(Div)), findsOneWidget);
      await press.up();
      await tester.pump();
      expect(changes, [true]);
      await tester.pumpWidget(host(.toggle(key: key, focusNode: focus)));
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.widget<Div>(controls).semantics!.properties.checked, isTrue);
    }
  });

  testWidgets('两倍字号与 RTL：标记和文字通常并排，32 宽时文字另起一行且可独立命中', (tester) async {
    for (final width in [32.0, 200.0]) {
      for (final radio in [false, true]) {
        final changes = <bool>[];
        final option = radio
            ? Radio<bool>.toggle(label: '更新', onChanged: changes.add)
            : Checkbox<bool>.toggle(label: '更新', onChanged: changes.add);
        await tester.pumpWidget(
          AndroidTestHost.build(
            MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(width: width, child: option),
            ),
            direction: .rtl,
          ),
        );
        final box = tester.getRect(find.byWidget(option));
        final marker = tester.getRect(find.byWidgetPredicate((w) => w is Div && w.child is IconData));
        final text = tester.getRect(label('更新'));
        expect(box.intersect(marker), marker);
        expect(box.intersect(text), text);
        expect(text.width, greaterThanOrEqualTo(28));
        if (width == 32) {
          expect(marker.size, const Size.square(32));
          expect(text.top - marker.bottom, greaterThanOrEqualTo(6), reason: '跨行文字应避开外绘的键盘焦点环');
          expect(text.height, greaterThanOrEqualTo(56));
        } else {
          expect(marker.size, const Size.square(40));
          expect(marker.left - text.right, greaterThanOrEqualTo(6), reason: '焦点环外保留至少 4 像素的留白');
          expect(text.center.dy, marker.center.dy);
        }
        // 标记和文字共用外层命中节点，直接点文字中心，验证跨行处也能激活。
        await tester.tapAt(text.center);
        await tester.pumpAndSettle();
        expect(changes, [true]);
      }
    }
  });

  testWidgets('整行热区随页面方向对齐起边，显式的根方向优先', (tester) async {
    for (final direction in [TextDirection.rtl, TextDirection.ltr]) {
      for (final override in [false, true]) {
        final forced = direction == .rtl ? TextDirection.ltr : TextDirection.rtl;
        final style = Style(alignment: AlignmentDirectional.centerStart, direction: override ? forced : null);
        final items = [Checkbox<bool>.toggle(label: '收藏', style: style), Radio<bool>.toggle(label: '旅行', style: style)];
        await tester.pumpWidget(
          AndroidTestHost.build(
            SizedBox(
              width: 256,
              child: Column(mainAxisSize: .min, crossAxisAlignment: .stretch, children: items),
            ),
            direction: direction,
          ),
        );
        for (final item in items) {
          final target = find.byWidget(item);
          final box = tester.getRect(target);
          final caption = tester.getRect(find.descendant(of: target, matching: find.byType(Wrap)));
          if ((override ? forced : direction) == TextDirection.rtl) {
            expect(caption.right, box.right);
          } else {
            expect(caption.left, box.left);
          }
        }
      }
    }
  });

  testWidgets('多选业务值与数量上下限由基础分组处理', (tester) async {
    final model = ValueNotifier<List<String>>(['照片']);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        CheckboxGroup<String>(
          min: 1,
          max: 2,
          modelValue: model,
          child: Wrap(
            children: [
              Checkbox(value: '照片', label: '照片'),
              Checkbox<String>(value: 'video', label: '视频'),
              Checkbox(value: '音频', label: '音频'),
            ],
          ),
        ),
      ),
    );
    await tester.tap(label('照片'), warnIfMissed: false);
    expect(model.value, ['照片']);
    await tester.tap(label('视频'));
    await tester.pumpAndSettle();
    expect(model.value, ['照片', 'video']);
    await tester.tap(label('音频'), warnIfMissed: false);
    expect(model.value, ['照片', 'video']);
    await tester.tap(label('照片'));
    await tester.pumpAndSettle();
    expect(model.value, ['video']);
  });

  testWidgets('独立半选点击、空格与读屏都只确认一次且不加入外层分组', (tester) async {
    final group = ValueNotifier<List<String>>([]);
    final model = ValueNotifier(true);
    final focus = FocusNode();
    final changes = <bool>[];
    addTearDown(group.dispose);
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        CheckboxGroup<String>(
          modelValue: group,
          child: Checkbox<bool>.toggle(
            label: '全部',
            modelValue: model,
            indeterminate: true,
            onChanged: changes.add,
            focusNode: focus,
          ),
        ),
      ),
    );
    await tester.tap(label('全部'));
    await tester.pumpAndSettle();
    expect(changes, [true]);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    final props = tester.renderObject<RenderDiv>(controls).semantics!.properties;
    expect(props.mixed, isTrue);
    props.onTap!();
    expect(changes, [true, true, true]);
    expect(group.value, isEmpty);
  });

  testWidgets('自定义半选标记与 RTL 长标签共用中心波纹，禁用不产生波纹', (tester) async {
    for (final disabled in [false, true]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Checkbox<bool>.toggle(
            label: '长标签',
            indeterminate: true,
            builder: (_, state) => Div(child: state == null ? Icons.remove : Icons.check),
            disabled: disabled,
          ),
          direction: .rtl,
          brightness: .dark,
        ),
      );
      final icon = find.byWidgetPredicate((w) => w is Div && w.child == Icons.remove);
      final center = tester.getCenter(icon);
      final gesture = await tester.startGesture(tester.getCenter(label('长标签')));
      await tester.pump(Duration(milliseconds: 100));
      final wave = find.byWidgetPredicate(
        (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
      );
      expect(wave, disabled ? findsNothing : findsOneWidget);
      if (!disabled) expect((tester.getCenter(wave) - center).distance, lessThan(1));
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('同帧请求超过上限，拒绝第二次时不改变外观、不通知业务', (tester) async {
    final model = ValueNotifier<List<String>>([]);
    final changes = <String>[];
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        CheckboxGroup<String>(
          modelValue: model,
          max: 1,
          onChanged: changes.addAll,
          child: Row(
            mainAxisSize: .min,
            children: [
              Checkbox(value: 'A', label: 'A'),
              Checkbox(value: 'B', label: 'B'),
            ],
          ),
        ),
      ),
    );
    final first = tester.renderObject<RenderDiv>(controls.first);
    final second = tester.renderObject<RenderDiv>(controls.last);
    first.semantics!.properties.onTap!();
    second.semantics!.properties.onTap!();
    await tester.pumpAndSettle();
    expect(model.value, ['A']);
    expect(second.semantics!.properties.checked, isFalse);
    expect(second.semantics!.properties.enabled, isFalse);
    expect(first.semantics!.properties.checked, isTrue);
    expect(changes, ['A']);
  });
}
