import 'dart:io';

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart';

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();
  final filter = RegExp(Platform.environment['UI_CASES'] ?? '.');
  final stress = Platform.environment['UI_STRESS'] == '1';
  if (filter.hasMatch('overview')) {
    testWidgets('顶栏原地切换版本和亮暗，保留项目名称和开关状态', (tester) async {
      final key = await Evidence.mount(tester, const GalleryApp(), const .new(1280, 880));
      final version = find.byKey(const Key('version'));
      final name = find.byKey(const Key('name'));
      final editor = tester.state<InputState>(name);
      editor.insertText('相册');
      final toggle = find.byKey(const Key('notify'));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final node = tester.element(toggle);
      for (final next in [AndroidVersion.m3, AndroidVersion.m2]) {
        await tester.tap(version);
        await tester.pumpAndSettle();
        final context = tester.element(name);
        expect((ComponentProvider.of(context) as AndroidComponents).version, next);
        expect(find.byType(ComponentProvider), findsOneWidget);
        expect(tester.state(name), same(editor));
        expect(editor.text, '相册');
        expect(tester.element(toggle), same(node));
        expect(tester.getSize(name).height, next == .m3 ? 56 : 44);
        if (next == .m3) {
          expect(Div.of(context).primary, const Color(0xff6750a4));
          await Evidence.save(tester, key, 'm3-desktop');
          await tester.tap(find.byKey(const Key('theme')));
          await tester.pumpAndSettle();
          expect(Div.of(context).primary, const Color(0xffd0bcff));
          await Evidence.save(tester, key, 'm3-dark');
        }
      }
    });

    testWidgets('桌面：注入、保存、弹出菜单、切换主题和组件页', (tester) async {
      final key = await Evidence.mount(tester, const GalleryApp(), const Size(1280, 880));
      expect(ComponentProvider.of(tester.element(find.byKey(const Key('save')))), isA<AndroidComponents>());
      await Evidence.save(tester, key, 'm2-desktop');
      await tester.tap(find.byKey(const Key('save')));
      await tester.pump();
      expect(GalleryFind.text('已保存 1 次'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const Key('popup')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(AndroidMenu), findsOneWidget);
      await Evidence.save(tester, key, 'm2-popup');
      await tester.tapAt(const Offset(480, 135));
      await tester.pumpAndSettle();
      expect(find.byType(AndroidMenu), findsNothing);
      await tester.tap(find.byKey(const Key('theme')));
      await tester.pumpAndSettle();
      await Evidence.save(tester, key, 'm2-dark');
      await tester.tap(find.byKey(const Key('open-input')));
      await tester.pump();
      expect(find.byKey(const Key('back')), findsOneWidget);
      await tester.tap(find.byKey(const Key('back')));
      await tester.pump();
      expect(find.byKey(const Key('save')), findsOneWidget);
    });

    testWidgets('手机：抽屉选择、方向与返回', (tester) async {
      final key = await Evidence.mount(tester, const GalleryApp(), const Size(390, 844));
      await Evidence.save(tester, key, 'm2-phone');
      await tester.tap(find.byKey(const Key('catalog')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nav-button')));
      // 按钮页会持续演示不定进度，只推进抽屉退场所需的帧。
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.byKey(const Key('nav-button')), findsNothing);
      expect(find.byKey(const Key('back')), findsOneWidget);
      await tester.tap(find.byKey(const Key('direction')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(Directionality.of(tester.element(find.byKey(const Key('back')))), TextDirection.rtl);
      expect(tester.takeException(), isNull);
    });
  }
  for (final entry in Exhibit.all.where((e) => filter.hasMatch(e.id))) {
    for (final version in AndroidVersion.values) {
      testWidgets('画廊 ${version.name} ${entry.id}：窄屏暗色与桌面', (tester) async {
        // 额外的可复核窄屏档位。只跑大字模式时无需重复渲染桌面。
        for (final narrow in [if (!stress) false, true]) {
          final size = stress
              ? const Size(320, 760)
              : narrow
              ? const Size(360, 844)
              : const Size(1240, 920);
          final key = await Evidence.mount(
            tester,
            GalleryApp(initialVersion: version, initialPage: entry, initialDark: narrow, initialRtl: narrow),
            size,
            scale: stress
                ? 1.5
                : narrow
                ? 1.15
                : 1,
          );
          expect(find.byWidget(entry.page), findsOneWidget);
          final suffix = stress
              ? 'large'
              : narrow
              ? 'rtl'
              : 'wide';
          await Evidence.save(tester, key, '${version.name}-${entry.id}-$suffix');
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 3));
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
