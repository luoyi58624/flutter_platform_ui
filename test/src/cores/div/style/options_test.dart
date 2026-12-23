import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/src/cores/div/style/cascade/resolver.dart';

void main() {
  test('局部渲染和文本配置独立合并、复制与清空', () {
    final options = ElStyleOptions(
      pixelSnap: true,
      physicalPixels: true,
      repaintBoundary: true,
      isAntiAlias: true,
      filterQuality: .medium,
      transformHitTests: true,
      ignoreSemantics: false,
    );
    final text = ElTextOptions(locale: Locale('zh'));
    final style = ElStyle(options: options, textOptions: text);
    final merged = style.merge(
      ElStyle(
        options: ElStyleOptions(pixelSnap: false),
        textOptions: ElTextOptions(textScaler: TextScaler.noScaling),
      ),
    );
    expect(merged.options, options.copyWith(pixelSnap: false));
    expect(merged.options!.physicalPixels, isTrue);
    expect(options.merge(ElStyleOptions(physicalPixels: false)), options.copyWith(physicalPixels: false));
    expect(options.copyWith(physicalPixels: null), isNot(options));
    expect(merged.textOptions, text.copyWith(textScaler: TextScaler.noScaling));
    expect(merged.options!.filterQuality, FilterQuality.medium);
    expect(merged.options!.copyWith(filterQuality: null).filterQuality, isNull);
    expect(merged.copyWith(options: null).options, isNull);
    expect(merged.copyWith(options: null).textOptions, merged.textOptions);
  });

  test('渲染配置不进入级联快照，嵌套变体也不能声明', () {
    final local = ElStyle(options: ElStyleOptions(pixelSnap: true));
    final resolved = StyleResolver.resolve(style: local, parent: null, state: 0);
    expect(resolved, StyleResolver.resolve(style: null, parent: null, state: 0));
    for (final variant in [
      ElStyle(onHover: ElStyle(onDark: local)),
      ElStyle(xs: local),
      ElStyle(onSelection: local),
      ElStyle(starting: local),
      ElStyle(
        animation: [
          ElAnimation(keyframes: {0: local, 100: ElStyle()}, animationDuration: Duration(seconds: 1)),
        ],
      ),
    ]) {
      expect(() => StyleResolver.resolve(style: variant, parent: null, state: 0), throwsArgumentError);
    }
  });
}
