import 'package:base_ui/base_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('组件预设按平台提供移动或桌面图标', (tester) async {
    await tester.pumpWidget(const ElView());
    final components = ElComponentProvider.of(tester.element(find.byType(ElView)));
    final mobile = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
      _ => false,
    };
    final icons = components.icons;
    expect(icons, mobile ? isA<ElMobilePlatformIcons>() : isA<ElDesktopPlatformIcons>());
    expect((icons.more as ElIcon).name, mobile ? 'ion:ellipsis-vertical' : 'fluent:more-horizontal-16-regular');
  }, variant: TargetPlatformVariant.all());

  test('移动端仅前进和返回图标随文字方向翻转', () {
    const icons = ElMobilePlatformIcons();
    expect(icons.back.matchTextDirection, isTrue);
    expect(icons.forward.matchTextDirection, isTrue);
    for (final icon in [
      icons.close,
      icons.menu,
      icons.more,
      icons.search,
      icons.add,
      icons.check,
      icons.expand,
      icons.collapse,
    ]) {
      expect(icon.matchTextDirection, isFalse, reason: icon.name);
    }
  });
}
