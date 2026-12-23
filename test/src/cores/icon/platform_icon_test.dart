import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('桌面预设转发到 Fluent 图标集', (tester) async {
    const icons = ElPlatformIcons.desktop();
    expect(const ElComponents().icons, same(icons));
    expect((icons.back as ElIcon).name, 'fluent:arrow-left-16-regular');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux}));

  testWidgets('移动预设转发到 Ionicons 图标集', (tester) async {
    const icons = ElPlatformIcons.mobile();
    expect(const ElComponents().icons, same(icons));
    expect((icons.back as ElIcon).name, 'ion:chevron-back-outline');
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
}
