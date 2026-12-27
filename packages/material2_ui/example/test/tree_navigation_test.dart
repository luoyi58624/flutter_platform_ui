import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show OffsetLayer, RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' hide Icon;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  for (final rtl in [false, true]) {
    testWidgets('随内容增高的树：外层画廊滚到当前文件，不把整个目录推回顶部 rtl=$rtl', (tester) async {
      final root = await Evidence.mount(
        tester,
        GalleryApp(initialPage: Exhibit.all.singleWhere((e) => e.id == 'tree'), initialRtl: rtl, initialDark: rtl),
        rtl ? const Size(360, 560) : const Size(1176, 720),
      );
      final tree = tester.widget<M2Tree>(find.byType(M2Tree)).controller;
      tree.expandAll();
      await tester.pumpAndSettle();
      Finder row(String id) => find.byKey(ValueKey<Object>(id));
      await tester.tap(row('assets/cover.jpg'));
      await tester.pumpAndSettle();
      expect(tree.selectedKey, 'assets/cover.jpg');
      expect(tree.verticalController.position.maxScrollExtent, 0);
      for (final end in [true, false]) {
        await tester.sendKeyEvent(end ? LogicalKeyboardKey.end : LogicalKeyboardKey.home);
        await tester.pumpAndSettle();
        final file = end ? 'README.md' : 'assets';
        expect(tree.selectedKey, file);
        await Evidence.save(tester, root, 'm2-tree-page-${rtl ? 'rtl' : 'ltr'}-${end ? 'end' : 'home'}');
        expect(row(file).hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(row(file)).dy, lessThanOrEqualTo(tester.view.physicalSize.height + .01));
        expect(tester.getTopLeft(row(file)).dy, greaterThanOrEqualTo(0));
      }
    });
  }
  for (final rtl in [false, true]) {
    testWidgets('万项目录首尾互跳：首帧就能读到文件，回到根节点仍在当前窗宽内截断 rtl=$rtl', (tester) async {
      const first = 'project_backup_2026_11_16_before_refactor.dart';
      const last = 'archive.dart';
      TreeItem tail = const TreeItem(value: last, label: last, leading: Icons.code);
      for (var i = 11; i >= 0; i--) {
        tail = TreeItem(value: 'folder$i', label: '目录 $i', leading: Icons.folder, children: [tail]);
      }
      final focus = FocusNode();
      final data = TreeController(
        items: [
          const TreeItem(value: first, label: first, leading: Icons.code),
          for (var i = 1; i < 9987; i++) TreeItem(value: i, label: 'file$i'),
          tail,
        ],
        focusNode: focus,
      )..expandAll();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        data.dispose();
        focus.dispose();
      });
      var builds = 0;
      final root = await Evidence.mount(
        tester,
        WidgetsApp(
          color: const Color(0xff5933c5),
          debugShowCheckedModeBanner: false,
          builder: (_, _) => Directionality(
            textDirection: rtl ? .rtl : .ltr,
            child: ThemeModeProvider(
              data: ThemeModeData(brightness: rtl ? .dark : .light),
              child: ComponentProvider(
                components: const M2Components(),
                child: ColoredBox(
                  color: Color(rtl ? 0xff252525 : 0xffffffff),
                  child: M2Tree(
                    controller: data,
                    height: 336,
                    builder: (_, _) {
                      builds++;
                      return null;
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const Size(300, 336),
      );
      final mode = rtl ? 'rtl' : 'ltr';
      focus.requestFocus();
      await tester.pumpAndSettle();
      builds = 0;
      for (final end in [true, false]) {
        await tester.sendKeyEvent(end ? LogicalKeyboardKey.end : LogicalKeyboardKey.home);
        await tester.pump();
        final target = end ? last : first;
        final name = 'm2-tree-$mode-${end ? 'tail' : 'home'}';
        // getRect 在帧尾回调后可能已经使用下一帧的偏移。读取当前实际图层，
        // 避开边框及滚动条，把选中行的文件名、图标与稳定帧逐像素比较。
        Future<List<int>?> paintedLabel() => tester.runAsync(() async {
          final boundary = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final layer = boundary.debugLayer! as OffsetLayer;
          final image = await layer.toImage(Rect.fromLTWH(12, end ? 296 : 8, 276, 32));
          try {
            return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        });

        final pixels = await paintedLabel();
        await Evidence.save(tester, root, '$name-first');
        expect(data.selectedKey, target);
        final label = find.byWidgetPredicate((w) => w is Div && w.child == target);
        final rect = tester.getRect(label);
        await tester.pumpAndSettle();
        await Evidence.save(tester, root, name);
        expect(pixels, isNotNull);
        expect(listEquals(pixels, await paintedLabel()), isTrue, reason: '$name 首帧定位不应滞后');
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(300));
        expect(tester.getRect(label), rect);
        expect(builds, lessThan(15), reason: '一次跳转只需挂载新视窗');
        builds = 0;
      }
      expect(data.horizontalController.offset, 0);
    });

    testWidgets('深层项目文件：End 同时定位双轴，文字不穿出标签框，Home 返回阅读起点 rtl=$rtl', (tester) async {
      const file = 'photo_journal_2026.dart';
      const names = [
        'project',
        'album',
        'lib',
        'src',
        'library',
        'photos',
        'trips',
        'autumn',
        'collection',
        'river',
        'suzhou',
        'city',
      ];
      TreeItem node = const TreeItem(value: file, label: file, leading: Icons.code);
      for (final folder in names.reversed) {
        node = TreeItem(value: folder, label: folder, leading: Icons.folder, children: [node]);
      }
      final focus = FocusNode();
      final data = TreeController(items: [node], focusNode: focus)..expandAll();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        data.dispose();
        focus.dispose();
      });
      final key = await Evidence.mount(
        tester,
        WidgetsApp(
          color: const Color(0xff5933c5),
          debugShowCheckedModeBanner: false,
          builder: (_, _) => Directionality(
            textDirection: rtl ? .rtl : .ltr,
            child: ThemeModeProvider(
              data: ThemeModeData(brightness: rtl ? .dark : .light),
              child: ComponentProvider(
                components: const M2Components(),
                child: ColoredBox(
                  color: Color(rtl ? 0xff252525 : 0xffffffff),
                  child: M2Tree(controller: data, height: 336),
                ),
              ),
            ),
          ),
        ),
        const Size(300, 336),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(data.selectedKey, file);
      expect(data.horizontalController.offset, greaterThan(0));

      // 仅验证布局宽度会漏掉越界绘制。读取标签右侧 6px：RTL 在图标间隙，LTR 在行尾留白。
      final rect = tester.getRect(find.byWidgetPredicate((w) => w is Div && w.child == file));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right + 7, lessThan(300));
      expect(rect.width, greaterThanOrEqualTo(94), reason: '300 宽的窗口不能只剩 pho…');
      expect(find.byKey(const ValueKey<Object>(file)).hitTestable(), findsOneWidget);
      final firstArrow = find.descendant(
        of: find.byKey(const ValueKey<Object>('trips')),
        matching: find.byWidgetPredicate((w) => w is Div && w.child == Icons.chevron_right),
      );
      expect(firstArrow.hitTestable(), findsOneWidget, reason: '不能为了文件名裁掉顶部路径的展开控件');
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final colors = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          return {
            for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++)
              for (var x = rect.right.ceil() + 1; x <= rect.right.ceil() + 6; x++)
                rgba.getUint32((y * image.width + x) * 4),
          };
        } finally {
          image.dispose();
        }
      });
      expect(colors, hasLength(1), reason: '只有选中行底色，不应出现任何字形');
      await Evidence.save(tester, key, rtl ? 'm2-tree-end-rtl' : 'm2-tree-end');
      await tester.sendKeyEvent(rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(data.selectedKey, 'city');
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(data.selectedKey, names.first);
      expect(data.horizontalController.offset, 0);
      expect(data.verticalController.offset, 0);
    });
  }
}
