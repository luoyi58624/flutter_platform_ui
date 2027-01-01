import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  final close = find.byElementPredicate((e) => e is DivElement && e.renderObject.semantics?.properties.label == '删除草稿');
  final surface = find.byWidgetPredicate((w) => w is Div && w.style?.height == 32 && w.style?.fontSize == 14);

  testWidgets('六种语义色在明暗四种卡面均有足够文字对比度', (t) async {
    final unreadable = <String>[];
    for (final mode in Brightness.values) {
      await t.pumpWidget(
        AndroidTestHost.build(
          Wrap(
            children: [
              for (final variant in ComponentVariant.values)
                for (final type in ThemeType.values) ...[
                  Tag(
                    style: .new(
                      vars: {Tokens.tag: AndroidTagThemeData(type: type, variant: variant)},
                    ),
                    label: '待办',
                  ),
                  Tag.toggle(
                    style: .new(
                      vars: {Tokens.tag: AndroidTagThemeData(type: type, variant: variant)},
                    ),
                    label: '选中',
                    value: true,
                  ),
                ],
            ],
          ),
          brightness: mode,
        ),
      );
      final tags = t.widgetList<Tag>(find.byType(Tag)).toList();
      expect(surface, findsNWidgets(tags.length));
      final bg = Div.of(t.element(surface.first)).currentBgColor;
      for (final (i, panel) in t.widgetList<Div>(surface).indexed) {
        final fill = Color.alphaBlend(panel.style!.bgColor ?? const Color(0x00000000), bg);
        final a = fill.computeLuminance();
        final b = Color.alphaBlend(panel.style!.color!, fill).computeLuminance();
        final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        if (ratio < 4.5) {
          final theme = tags[i].style!.vars![Tokens.tag] as AndroidTagThemeData;
          unreadable.add(
            '${mode.name} ${theme.variant!.name} ${theme.type!.name} ${tags[i].label}: ${ratio.toStringAsFixed(2)}',
          );
        }
      }
    }
    expect(unreadable, isEmpty);
  });

  testWidgets('删除列上沿与下沿只触发删除，滑出取消不触发主体', (t) async {
    for (final direction in TextDirection.values) {
      var removed = 0, pressed = 0;
      await t.pumpWidget(
        AndroidTestHost.build(
          Tag.toggle(
            label: '草稿',
            closable: true,
            style: .new(vars: {Tokens.tag: AndroidTagThemeData(closeSemanticLabel: '删除草稿')}),
            onPressed: () => pressed++,
            onClose: () => removed++,
          ),
          direction: direction,
        ),
      );
      final panel = t.getRect(find.byType(Tag));
      final x = t.getCenter(close).dx;
      await t.tapAt(Offset(x, panel.top + 1));
      await t.pumpAndSettle();
      expect((removed, pressed), (1, 0));
      await t.tapAt(Offset(x, panel.bottom - 1));
      await t.pumpAndSettle();
      await t.drag(close, const Offset(0, 90));
      await t.pumpAndSettle();
      expect((removed, pressed), (2, 0));
      expect(t.getSize(close), const Size.square(48));
    }
  });

  testWidgets('紧约束下已选中的可删除标签不溢出，RTL 大字优先保留关闭', (t) async {
    for (final width in [72.0, 48.0, 32.0]) {
      var removed = 0;
      await t.pumpWidget(
        AndroidTestHost.build(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: width,
              child: Tag.toggle(
                value: true,
                label: '草稿',
                closable: true,
                style: .new(vars: {Tokens.tag: AndroidTagThemeData(closeSemanticLabel: '删除草稿')}),
                onClose: () => removed++,
              ),
            ),
          ),
          direction: .rtl,
        ),
      );
      expect(t.takeException(), isNull);
      final bounds = t.getRect(find.byType(Tag));
      expect(bounds.intersect(t.getRect(close)), t.getRect(close));
      await t.tap(close);
      await t.pumpAndSettle();
      expect(removed, 1);
    }
  });

  testWidgets('相邻标签零间距时按实际列命中，最少一项只锁定删除，读屏区分名称', (t) async {
    for (final direction in TextDirection.values) {
      final model = ValueNotifier<List<String>>(['杭州', '上海']);
      addTearDown(model.dispose);
      final calls = <String>[];
      await t.pumpWidget(
        AndroidTestHost.build(
          TagGroup<String>.closable(
            modelValue: model,
            spacing: 0,
            min: 1,
            children: [
              for (final city in ['杭州', '上海'])
                Tag(label: city, onPressed: () => calls.add(city), onClose: () => calls.add('删除$city')),
            ],
          ),
          direction: direction,
        ),
      );
      final first = find.byElementPredicate(
        (e) => e is DivElement && e.renderObject.semantics?.properties.label == '移除标签 杭州',
      );
      final second = find.byElementPredicate(
        (e) => e is DivElement && e.renderObject.semantics?.properties.label == '移除标签 上海',
      );
      expect(find.semantics.byPredicate((node) => node.label == '移除标签 杭州'), findsOne);
      expect(find.semantics.byPredicate((node) => node.label == '移除标签 上海'), findsOne);
      final rect = t.getRect(first);
      final rtl = direction == .rtl;
      final edge = rtl ? rect.centerLeft : rect.centerRight;
      final step = Offset(rtl ? -1 : 1, 0);
      await t.tapAt(edge + step);
      await t.pumpAndSettle();
      expect(calls, ['上海']);
      await t.tapAt(edge - step);
      await t.pumpAndSettle();
      expect(calls, ['上海', '删除杭州']);
      expect(model.value, ['上海']);
      expect(t.renderObject<RenderDiv>(second).semantics!.properties.enabled, isFalse);
      expect(t.widget<Div>(second).style!.onDisabled!.opacity, .38);
      await t.tapAt(t.getRect(second).topCenter + const Offset(0, 1));
      await t.pumpAndSettle();
      expect(calls, ['上海', '删除杭州']);
      await t.tap(find.byWidgetPredicate((w) => w is Div && w.child == '上海'));
      await t.pumpAndSettle();
      expect(calls, ['上海', '删除杭州', '上海']);
    }
  });

  testWidgets('标签和关闭按钮显式尺寸优先，选中态按实际合成底色校正，指定前景色不变', (t) async {
    await t.pumpWidget(
      AndroidTestHost.build(
        const Tag.toggle(
          label: '草稿',
          value: true,
          style: .new(
            width: 128,
            height: 28,
            onSelected: .new(bgColor: .new(0xddffffff)),
            vars: {
              Tokens.tag: AndroidTagThemeData(
                closeStyle: .new(width: 30, height: 24, iconColor: .new(0xff991144)),
                variant: .flat,
                closeSemanticLabel: '删除草稿',
              ),
            },
          ),
          closable: true,
        ),
        direction: .rtl,
      ),
    );
    final panel = find.byWidgetPredicate((w) => w is Div && w.style?.height == 28);
    expect(t.getSize(find.byType(Tag)), const Size(128, 28));
    expect(t.getSize(close), const Size(30, 24));
    expect(t.widget<Div>(close).style!.iconColor, const Color(0xff991144));
    expect(t.widget<Div>(panel).style!.color, const Color(0xff000000));
    expect(t.getRect(close).left, t.getRect(panel).left);
  });

  testWidgets('连续键盘移除只在可用关闭按钮之间接力，遇到下限不再删除', (t) async {
    final cities = ValueNotifier<List<String>>(['杭州', '宁波', '绍兴']);
    addTearDown(cities.dispose);
    await t.pumpWidget(
      AndroidTestHost.build(
        TagGroup<String>.closable(
          modelValue: cities,
          min: 1,
          children: [for (final city in cities.value) Tag(label: city)],
        ),
      ),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    for (final remaining in [2, 1, 1]) {
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(cities.value, hasLength(remaining));
    }
    expect(cities.value, ['绍兴']);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('键盘从可选主体切到删除按钮，Enter 只执行删除一次', (t) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    var removed = 0, pressed = 0;
    await t.pumpWidget(
      AndroidTestHost.build(
        Tag.toggle(
          focusNode: node,
          label: '草稿',
          closable: true,
          style: .new(vars: {Tokens.tag: AndroidTagThemeData(closeSemanticLabel: '删除草稿')}),
          onPressed: () => pressed++,
          onClose: () => removed++,
        ),
      ),
    );
    node.requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    expect(node.hasPrimaryFocus, isFalse);
    expect(
      find.byWidgetPredicate((w) => w is Div && w.child == Icons.cancel && w.style?.border != null),
      findsOneWidget,
    );
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect((removed, pressed), (1, 0));
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));
}
