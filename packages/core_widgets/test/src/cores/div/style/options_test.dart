import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/style/cascade/resolver.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('局部渲染和文本配置独立合并、复制与清空', () {
    final options = StyleOptions(
      pixelSnap: true,
      physicalPixels: true,
      repaintBoundary: true,
      isAntiAlias: true,
      filterQuality: .medium,
      transformHitTests: true,
      ignoreSemantics: false,
    );
    final text = TextOptions(locale: Locale('zh'));
    final style = Style(options: options, textOptions: text);
    final merged = style.merge(
      Style(
        options: StyleOptions(pixelSnap: false),
        textOptions: TextOptions(textScaler: TextScaler.noScaling),
      ),
    );
    expect(merged.options, options.copyWith(pixelSnap: false));
    expect(merged.options!.physicalPixels, isTrue);
    expect(options.merge(StyleOptions(physicalPixels: false)), options.copyWith(physicalPixels: false));
    expect(options.copyWith(physicalPixels: null), isNot(options));
    expect(merged.textOptions, text.copyWith(textScaler: TextScaler.noScaling));
    expect(merged.options!.filterQuality, FilterQuality.medium);
    expect(merged.options!.copyWith(filterQuality: null).filterQuality, isNull);
    expect(merged.copyWith(options: null).options, isNull);
    expect(merged.copyWith(options: null).textOptions, merged.textOptions);
  });

  test('渲染配置不进入级联快照，嵌套变体也不能声明', () {
    final local = Style(options: StyleOptions(pixelSnap: true));
    final resolved = StyleResolver.resolve(style: local, parent: null, state: 0);
    expect(resolved, StyleResolver.resolve(style: null, parent: null, state: 0));
    for (final variant in [
      Style(onHover: Style(onDark: local)),
      Style(xs: local),
      Style(onSelection: local),
      Style(starting: local),
      Style(
        animation: [
          Animation(keyframes: {0: local, 100: Style()}, animationDuration: Duration(seconds: 1)),
        ],
      ),
    ]) {
      expect(() => StyleResolver.resolve(style: variant, parent: null, state: 0), throwsArgumentError);
    }
  });
}
