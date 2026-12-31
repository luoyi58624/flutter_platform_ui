import 'package:core_widgets/cores.dart' show Div, RenderDiv, StyleEngin;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivTestAccess;
import 'package:core_widgets/src/cores/div/style/internal/cascade/tick.dart';
import 'package:core_widgets/src/styles/style/style.dart' show DivState;
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show TextPainter;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('局部渲染和文本配置独立合并、复制与清空', () {
    const options = StyleOptions(pixelSnap: true, snapDecoration: true, physicalPixels: true, isAntiAlias: true);
    const text = TextOptions(locale: .new('zh'));
    const style = Style(options: options, textOptions: text);
    final merged = style.merge(
      const .new(
        options: .new(pixelSnap: false, isAntiAlias: false),
        textOptions: .new(textScaler: .noScaling),
      ),
    );
    expect(merged.options, options.copyWith(pixelSnap: false, isAntiAlias: false));
    expect(merged.options!.physicalPixels, isTrue);
    expect(merged.options!.snapDecoration, isTrue);
    expect(merged.options!.isAntiAlias, isFalse);
    expect(merged.options!.copyWith(isAntiAlias: null).isAntiAlias, isNull);
    expect(options.merge(const .new(snapDecoration: false)), options.copyWith(snapDecoration: false));
    expect(options.copyWith(snapDecoration: null), isNot(options));
    expect(options.merge(const .new(physicalPixels: false)), options.copyWith(physicalPixels: false));
    expect(options.copyWith(physicalPixels: null), isNot(options));
    expect(merged.textOptions, text.copyWith(textScaler: TextScaler.noScaling));
    expect(merged.copyWith(options: null).options, isNull);
    expect(merged.copyWith(options: null).textOptions, merged.textOptions);
  });

  test('完整结果比较本地配置，继承只比较投影；子级不复制局部槽', () {
    const local = Style(options: .new(pixelSnap: true));
    final resolved = StyleEngin.evaluate(style: local, parent: null, state: 0);
    final empty = StyleEngin.evaluate(style: null, parent: null, state: 0);
    expect(resolved, isNot(empty));
    expect(resolved.options?.pixelSnap, isTrue);
    expect(resolved.inheritedValuesDiffer(empty), isFalse);
    expect(resolved.copyWith(local: null), empty);
    expect(resolved.copyWith(), resolved);
    expect({resolved, empty, resolved.copyWith()}, hasLength(2));
    expect(StyleEngin.evaluate(style: null, parent: resolved, state: 0).local, isNull);
    for (final values in [
      ResolvedStyle.localValues(textOptions: const .new(textBaseline: .ideographic)),
      ResolvedStyle.localValues(userSelect: .all),
      ResolvedStyle.localValues(selectionColor: const .new(0xffff0000)),
      ResolvedStyle.localValues(selectionBackgroundColor: const .new(0xffff0000)),
    ]) {
      final result = empty.copyWith(local: values);
      expect(result, isNot(empty));
      expect(result.inheritedValuesDiffer(empty), isFalse);
      final (sample, _) = CascadeTick.writeFieldsFromAnimation(oldCommitted: result, fieldValues: {.opacity: 0.5});
      expect(sample.local, values);
    }
  });

  test('普通变体按层覆盖，选区颜色深度优先逐槽覆盖，本地选择声明不下传', () {
    const green = Color(0xff00ff00), blue = Color(0xff0000ff), red = Color(0xffff0000);
    const local = Style(
      userSelect: .all,
      onSelection: .new(bgColor: red),
      onHover: .new(
        onSelected: .new(
          color: green,
          onSelection: .new(color: green),
        ),
      ),
      onDark: .new(
        color: blue,
        onSelection: .new(color: blue),
      ),
    );
    final bits = (1 << DivState.hovered.index) | (1 << DivState.selected.index) | (1 << DivState.dark.index);
    final result = StyleEngin.evaluate(style: local, parent: null, state: bits);
    expect(result.userSelect, UserSelect.all);
    expect(result.currentColor, green);
    expect(result.selectionColor, blue);
    expect(result.selectionBackgroundColor, red);
    expect(result.box.bgColor, isNull);
    final child = StyleEngin.evaluate(style: null, parent: result, state: bits);
    expect(child.local, isNull);
    expect(child.currentColor, green);
  });

  testWidgets('只改变文字基线配置时重新排版，真实基线与 Flutter 段落一致', (tester) async {
    var layouts = 0;
    for (final distribution in [TextLeadingDistribution.even, TextLeadingDistribution.proportional]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Center(
            child: Baseline(
              baseline: 60,
              baselineType: .alphabetic,
              child: Div(
                style: .new(fontSize: 18, lineHeight: 2, textOptions: .new(leadingDistribution: distribution)),
                child: 'Ag',
              ),
            ),
          ),
        ),
      );
      final box = tester.renderObject<RenderDiv>(find.byType(Div));
      final face = box.committedResolvedStyle.effectiveTextStyle();
      expect(face.leadingDistribution, distribution);
      final painter = flutter.TextPainter(
        text: TextSpan(text: 'Ag', style: face),
        textDirection: .ltr,
      )..layout();
      addTearDown(painter.dispose);
      expect(box.size, painter.size);
      expect(box.debugLayoutCount, greaterThan(layouts));
      layouts = box.debugLayoutCount;
      final dy = tester.getTopLeft(find.byType(Div)).dy - tester.getTopLeft(find.byType(Baseline)).dy;
      expect(60 - dy, closeTo(painter.computeDistanceToActualBaseline(.alphabetic), 1e-6));
    }
  });

  test('局部配置在未命中的嵌套变体、选区、入场和动画内仍非法', () {
    const local = Style(options: .new(pixelSnap: true));
    for (final variant in [
      Style(onHover: .new(onDark: local)),
      Style(xs: local),
      Style(onSelection: local),
      Style(starting: local),
      Style(
        animation: [
          .new(keyframes: {0: local, 100: .new()}, animationDuration: .new(seconds: 1)),
        ],
      ),
    ]) {
      expect(() => StyleEngin.evaluate(style: variant, parent: null, state: 0), throwsArgumentError);
    }
  });

  test('已经作为根扫描的声明作为变体时仍检查本层配置，失败不发布半张路径表', () {
    const local = Style(
      textOptions: .new(locale: .new('zh')),
      onHover: .new(width: 20),
    );
    expect(StyleEngin.evaluate(style: local, parent: null, state: 0).textOptions, local.textOptions);
    for (final style in const <Style>[
      .new(onDark: local),
      .new(onSelection: local),
      .new(
        onHover: .new(starting: .new(onTap: local)),
      ),
    ]) {
      for (var i = 0; i < 2; i++) {
        expect(() => StyleEngin.evaluate(style: style, parent: null, state: 0), throwsArgumentError);
      }
    }
  });
}
