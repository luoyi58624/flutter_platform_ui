import 'dart:io';

import 'package:flutter/services.dart';
import 'package:core_widgets/cores.dart' show DocsSelection;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:m2_example/src/widgets/demo_code.dart';
import 'package:material2_ui/material2_ui.dart' show ScrollScope, M2IconButton, M2Button;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

/// 与 flutter test --no-test-assets 兼容，读取实际示例而非伪造代码文本。
class _Files extends CachingAssetBundle {
  final reads = <String>[];
  bool fail = false;

  @override
  Future<ByteData> load(String key) async {
    reads.add(key);
    if (fail) throw StateError('missing asset');
    return ByteData.sublistView(File(key).readAsBytesSync());
  }
}

void main() {
  Evidence.enableShadows();
  Finder toggle(String path) => find.byKey(ValueKey('code-toggle:$path'));
  final panel = find.byType(DocsSelection);
  final copy = find.byKey(const ValueKey('code-copy'));

  test('每个详情和概览都来自实际演示文件，复制结果不依赖画廊的私有路径', () async {
    final files = _Files();
    final paths = [
      for (final entry in Exhibit.all) ...[
        entry.path,
        if (entry.extra case final more?) 'lib/src/examples/${more.id}.dart',
      ],
      for (final id in ['button', 'input', 'switch', 'popup_menu']) 'lib/src/previews/$id.dart',
    ];
    expect(paths.toSet(), hasLength(40));
    for (final path in paths) {
      final source = await DemoSource.load(files, path);
      expect(source, contains("import 'package:material2_ui/material2_ui.dart';"), reason: path);
      expect(source, isNot(contains(RegExp(r'''import ['"][.\w/]*widgets/'''))), reason: path);
      expect(source, isNot(contains('package:m2_example/')));
      expect(source, isNot(contains('package:flutter/widgets.dart')));
      expect(source, isNot(contains('package:material_ui/')));
      expect(source, contains('package:core_widgets/flutter_widgets.dart'));
      expect(
        source,
        contains(File(path).readAsStringSync().replaceAll('\r\n', '\n').split('class ').last.trim()),
        reason: path,
      );
      if (source.contains('MyCard(')) expect(source, contains('class MyCard extends'));
      if (source.contains('MyLoadingBuilder(')) expect(source, contains('class MyLoadingBuilder extends'));
    }
  });

  testWidgets('图标按钮页展开、收起和再次展开源码时，原来的演示与按钮保持原位', (tester) async {
    final entry = Exhibit.named('icon_button');
    await Evidence.mount(
      tester,
      DefaultAssetBundle(
        bundle: _Files(),
        child: GalleryApp(initialPage: entry),
      ),
      const .new(1268, 684),
    );
    final handle = toggle(entry.path);
    final page = ScrollScope.maybeOf(tester.element(handle), axis: .vertical)!;
    final offset = page.pixels;
    final extent = page.maxScrollExtent;
    final origin = tester.getTopLeft(handle);
    for (final open in [true, false, true]) {
      await tester.tap(handle);
      await tester.pump();
      expect(page.pixels, offset);
      await tester.pumpAndSettle();
      expect(panel, open ? findsOneWidget : findsNothing);
      // 面板可以延伸到屏幕下方，增长的应是可滚动范围，而不是当前偏移。
      expect(page.maxScrollExtent, open ? greaterThan(extent) : equals(extent));
      expect(page.pixels, offset);
      expect(tester.getTopLeft(handle), origin);
    }
  });

  testWidgets('未展开不读取；总览预览独立展开，换肤和折叠不清空保存记录', (tester) async {
    final files = _Files();
    final key = await Evidence.mount(
      tester,
      DefaultAssetBundle(bundle: files, child: const GalleryApp()),
      const .new(1280, 920),
    );
    expect(find.byType(DemoCode), findsNWidgets(4));
    expect(files.reads, isEmpty);
    await Evidence.save(tester, key, 'm2-code-home');
    await tester.tap(find.byKey(const Key('save')));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    final first = toggle('lib/src/previews/button.dart');
    final second = toggle('lib/src/previews/input.dart');
    final origin = tester.getTopLeft(first);
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(first), origin);
    expect(files.reads, ['lib/src/previews/button.dart']);
    expect(GalleryFind.text('button.dart'), findsOneWidget);
    expect(panel, findsOneWidget);
    await tester.tap(second);
    await tester.pumpAndSettle();
    expect(panel, findsNWidgets(2));
    await tester.tap(find.byKey(const Key('theme')));
    await tester.pumpAndSettle();
    await Evidence.save(tester, key, 'm2-code-overview');
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('已保存 1 次'), findsOneWidget);
    expect(GalleryFind.text('input.dart'), findsOneWidget);
    expect(GalleryFind.text('button.dart'), findsNothing);
    await tester.tap(second);
    await tester.pumpAndSettle();
    for (final name in ['switch', 'popup_menu']) {
      final handle = toggle('lib/src/previews/$name.dart');
      await ScrollScope.reveal(tester.element(handle));
      await tester.pumpAndSettle();
      final anchor = tester.getTopLeft(handle);
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(handle), anchor);
      expect(GalleryFind.text('$name.dart'), findsOneWidget);
      expect(copy.hitTestable(), findsOneWidget);
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    }
  });

  testWidgets('详情两个演示代码互不混用；展开、复制完整文本与确认状态', (tester) async {
    final files = _Files();
    const path = 'lib/src/examples/button.dart';
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final key = await Evidence.mount(
      tester,
      DefaultAssetBundle(
        bundle: files,
        child: GalleryApp(initialPage: Exhibit.named('button')),
      ),
      const Size(1280, 920),
    );
    expect(find.byType(DemoCode), findsNWidgets(2));
    await tester.tap(toggle(path));
    await tester.pumpAndSettle();
    expect(GalleryFind.text('button.dart'), findsOneWidget);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(clipboard, await DemoSource.load(files, path));
    expect(clipboard, contains('class _Booking'));
    expect(clipboard, isNot(contains('class _Variants')));
    await Evidence.save(tester, key, 'm2-code-copy');
    await tester.tap(toggle(path));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(panel, findsNothing);
    final second = toggle('lib/src/examples/button_variants.dart');
    await ScrollScope.reveal(tester.element(second));
    await tester.pumpAndSettle();
    await tester.tap(second);
    await tester.pumpAndSettle();
    await Evidence.save(tester, key, 'm2-code-two-demos');
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(clipboard, contains('class _Variants'));
    expect(clipboard, isNot(contains('class _Booking')));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('键盘可反复展开、收起同一演示，读屏名称与展开状态一致', (tester) async {
    final files = _Files();
    final entry = Exhibit.named('switch');
    await Evidence.mount(
      tester,
      DefaultAssetBundle(
        bundle: files,
        child: GalleryApp(initialPage: entry),
      ),
      const Size(1176, 900),
    );
    final handle = toggle(entry.path);
    final button = find.ancestor(of: handle, matching: find.byType(MergeSemantics)).first;
    void check(bool open) {
      expect(
        tester.getSemantics(button),
        isSemantics(label: open ? '收起开关示例代码' : '查看开关示例代码', isButton: true, hasExpandedState: true, isExpanded: open),
      );
      expect(panel, open ? findsOneWidget : findsNothing);
    }

    check(false);
    Future<void> tabTo(Finder target, int maxTabs) async {
      final focused = find.descendant(
        of: target,
        matching: find.byElementPredicate((e) => e == FocusManager.instance.primaryFocus?.context),
      );
      for (var i = 0; i < maxTabs && focused.evaluate().isEmpty; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(focused, findsOneWidget);
    }

    // 从返回按钮经过四行开关到源码。焦点不能跳回侧栏或停在禁用项。
    await tabTo(handle, 5);
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      check(true);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      check(false);
    }
    expect(files.reads.where((name) => name == entry.path), hasLength(1));
    const states = 'lib/src/examples/switch_states.dart';
    await tabTo(toggle(states), 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('switch_states.dart'), findsOneWidget);
    expect(GalleryFind.text('switch.dart'), findsNothing);
    expect(files.reads.where((name) => name == states), hasLength(1));
  });

  testWidgets('窄屏暗色 RTL 放大字号，代码保持 LTR，可关闭换行，读取失败可重试', (tester) async {
    final files = _Files()..fail = true;
    final entry = Exhibit.named('switch');
    final key = await Evidence.mount(
      tester,
      DefaultAssetBundle(
        bundle: files,
        child: GalleryApp(initialPage: entry, initialRtl: true, initialDark: true),
      ),
      const Size(320, 740),
      scale: 1.65,
    );
    final handle = toggle(entry.path);
    await ScrollScope.reveal(tester.element(handle));
    await tester.pumpAndSettle();
    await tester.tap(handle);
    await tester.pumpAndSettle();
    final retry = find.byWidgetPredicate((w) => w is M2Button && w.child == '加载失败，重新加载');
    expect(files.reads, isNotEmpty);
    files.fail = false;
    await ScrollScope.reveal(tester.element(retry));
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(Directionality.of(tester.element(panel)), TextDirection.ltr);
    await Evidence.save(tester, key, 'm2-code-narrow');
    await tester.tap(find.byWidgetPredicate((w) => w is M2IconButton && w.tooltip == '关闭自动换行'));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is M2IconButton && w.tooltip == '开启自动换行'), findsOneWidget);
    final before = tester.getTopLeft(panel);
    await tester.dragFrom(before + const Offset(160, 60), const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(panel).dx, lessThan(before.dx - 60));
    await Evidence.save(tester, key, 'm2-code-scroll');
    expect(tester.takeException(), isNull);
  });
}
