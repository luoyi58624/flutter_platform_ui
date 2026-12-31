import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show Icons, AndroidIconButton;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  const coast = '海岸漫步';
  const camp = '山间露营';
  Finder action(String hint, {String album = coast}) =>
      find.byWidgetPredicate((w) => w is AndroidIconButton && w.semanticLabel == album && w.tooltip == hint);

  Future<GlobalKey> mount(WidgetTester tester, {bool compact = false}) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('icon_button'), initialDark: compact, initialRtl: compact),
      compact ? const Size(320, 760) : const Size(1240, 920),
      scale: compact ? 1.5 : 1,
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
    return key;
  }

  testWidgets('320 宽大字 RTL：上传时可以收藏但不能重复上传或分享，完成后开启和撤回分享', (tester) async {
    final key = await mount(tester, compact: true);
    final star = action('收藏');
    final send = action('上传相册');
    final locked = action('上传后可分享');
    for (final button in [star, send, locked]) {
      expect(tester.getSize(button), const Size.square(48));
    }
    expect(tester.getCenter(star).dx, greaterThan(tester.getCenter(send).dx));
    expect(tester.getSemantics(star).getSemanticsData().tooltip, '收藏');
    expect(tester.widget<Text>(GalleryFind.text('12 张 · 仅在本机')).style!.direction, TextDirection.ltr);
    expect(tester.getSemantics(locked).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    await tester.tap(locked);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('12 张 · 仅在本机'), findsOneWidget);

    final other = action('开启分享', album: camp);
    final unchanged = tester.widget(other);
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final busy = action('正在上传');
    expect(tester.widget<AndroidIconButton>(busy).loading, isTrue);
    expect(tester.getSemantics(busy).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    await tester.tap(busy);
    await tester.tap(locked);
    await tester.tap(star);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.widget<AndroidIconButton>(action('取消收藏')).icon, Icons.star);
    expect(GalleryFind.text('12 张 · 正在上传'), findsOneWidget);
    await Evidence.save(tester, key, 'icons-album-upload-rtl');

    // 从首次激活开始算 1.6 秒，重复点击没有重新计时。
    await tester.pump(const Duration(milliseconds: 900));
    expect(GalleryFind.text('12 张 · 上传完成'), findsOneWidget);
    await tester.tap(action('开启分享'));
    await tester.pumpAndSettle();
    expect(GalleryFind.text('12 张 · 正在分享'), findsOneWidget);
    await Evidence.save(tester, key, 'icons-album-share-rtl');
    await tester.tap(action('停止分享'));
    await tester.pumpAndSettle();
    expect(GalleryFind.text('12 张 · 上传完成'), findsOneWidget);
    expect(tester.widget(other), same(unchanged));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('桌面：读屏可独立操作第二本相册；移除云端副本关闭分享，上传中离开释放任务', (tester) async {
    await mount(tester);
    final share = tester.getSemantics(action('开启分享', album: camp));
    share.owner!.performAction(share.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('26 张 · 正在分享'), findsOneWidget);
    await tester.tap(action('移除云端副本', album: camp));
    await tester.pumpAndSettle();
    expect(action('上传后可分享', album: camp), findsOneWidget);
    expect(action('取消收藏', album: camp), findsOneWidget);
    expect(GalleryFind.text('12 张 · 仅在本机'), findsOneWidget);
    await tester.tap(action('上传相册', album: camp));
    await tester.pump();
    expect(GalleryFind.text('26 张 · 正在上传'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
