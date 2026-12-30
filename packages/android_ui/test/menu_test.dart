import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupMenu;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);
  Finder row(String title) => find
      .ancestor(
        of: label(title),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
      )
      .first;
  Finder panel() => find
      .descendant(
        of: find.byType(Menu).first,
        matching: find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow != null),
      )
      .first;

  testWidgets('面板最小 196 宽/4 圆角/8 海拔，普通命令不预留勾选框', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidMenu(
          items: [
            AndroidMenuItem(title: '复制', leading: Icons.content_copy, shortcut: Shortcut.copy),
            AndroidMenuItem(
              title: '更多',
              children: [AndroidMenuItem(title: '详情')],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final style = tester.widget<Div>(panel()).style!;
    expect(tester.getSize(find.byType(Menu)).width, 196);
    expect(style.borderRadius, BorderRadius.circular(4));
    expect(style.boxShadow, AndroidShadow.elevation(8));
    expect(style.bgColor, Color(0xffffffff));
    final base = tester.widget<Menu>(find.byType(Menu)).style;
    expect((base.leadingGap, base.trailingGap, base.shortcutGap), (16, 12, 16));
    expect(base.submenuIcon, Icons.chevron_right);
    expect(base.selectedIcon, isNull);
    expect(base.checkIndicator!.width, 48);
    expect(find.descendant(of: row('复制'), matching: find.byKey(const ValueKey('menu-trailing'))), findsNothing);
    final vars = Div.of(tester.element(label('复制')));
    expect(vars.currentColor, const Color(0xde000000));
    expect(vars.textStyle.fontWeight, FontWeight.w500);
    expect(vars.textStyle.fontFamily, isNull);
    expect(vars.textStyle.fontFamilyFallback, isNull);
  });

  testWidgets('带图标、无图标和子菜单的标题共用起边，拉宽后两侧列仍镜像贴边', (t) async {
    for (final direction in TextDirection.values) {
      for (final width in [224.0, 328.0]) {
        await t.pumpWidget(
          AndroidTestHost.build(
            SizedBox(
              width: width,
              child: const AndroidMenu(
                items: [
                  AndroidMenuItem(title: '复制', leading: Icons.content_copy, shortcut: .copy),
                  AndroidMenuItem(title: '粘贴'),
                  AndroidMenuItem(
                    title: '排序',
                    children: [AndroidMenuItem(title: '名称')],
                  ),
                ],
              ),
            ),
            direction: direction,
          ),
        );
        await t.pumpAndSettle();
        final box = t.getRect(panel());
        for (final name in ['复制', '粘贴', '排序']) {
          final text = t.getRect(label(name));
          expect(direction == .ltr ? text.left - box.left : box.right - text.right, 56);
          expect(text.center.dy, t.getCenter(row(name)).dy);
          expect(t.getSize(row(name)).width, width);
        }
        final icon = t.getCenter(find.byWidgetPredicate((w) => w is Div && w.child == Icons.content_copy));
        final arrow = t.getCenter(find.byWidgetPredicate((w) => w is Div && w.child == Icons.chevron_right));
        expect(direction == .ltr ? icon.dx - box.left : box.right - icon.dx, 28);
        expect(direction == .ltr ? box.right - arrow.dx : arrow.dx - box.left, 28);
        expect(icon.dy, t.getCenter(label('复制')).dy);
        expect(arrow.dy, t.getCenter(label('排序')).dy);
      }
    }
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('暗色与透明面板按合成底色取字色，主题逐层覆盖且零海拔移除阴影', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: .new(
            vars: {
              Tokens.menu: MenuStyle(
                style: .new(bgColor: .new(0x80000000), borderRadius: .circular(10), boxShadow: []),
              ),
            },
          ),
          child: AndroidMenu(
            items: [AndroidMenuItem(title: '主题')],
            style: .new(style: .new(borderRadius: .circular(12))),
          ),
        ),
        brightness: .dark,
        direction: .rtl,
      ),
    );
    final style = tester.widget<Div>(panel()).style!;
    final vars = Div.of(tester.element(label('主题')));
    expect(style.boxShadow, isEmpty);
    expect(style.borderRadius, BorderRadius.circular(12));
    expect(style.color, Color(0xffffffff));
    expect(vars.currentBgColor, Color.alphaBlend(Color(0x80000000), Color(0xff181818)));
    expect(tester.widget<Menu>(find.byType(Menu)).style.submenuIcon, Icons.chevron_right);
  });

  testWidgets('双向排版仅镜像一次箭头，长标题撑开面板，快捷键间距始终位于标题一侧', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Directionality(
            textDirection: direction,
            child: const AndroidMenu(
              items: [
                AndroidMenuItem(title: 'Copy permanent link', leading: Icons.content_copy, shortcut: Shortcut.copy),
                AndroidMenuItem(
                  title: '排序方式',
                  children: [AndroidMenuItem(title: '名称')],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Menu)).width, greaterThan(224));
      final arrow = find.byWidgetPredicate((w) => w is Div && w.child == Icons.chevron_right);
      final resolved = tester.renderObject<RenderDiv>(arrow).committedResolvedStyle;
      expect(Icons.chevron_right.matchTextDirection, isTrue);
      expect(resolved.inheritedBox.direction, direction);
      final delta = tester.getCenter(arrow).dx - tester.getCenter(label('排序方式')).dx;
      expect(delta.isNegative, direction == .rtl);
      final shortcut = find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label);
      final style = tester.renderObject<RenderDiv>(shortcut).committedResolvedStyle;
      expect(style.inheritedBox.direction, direction);
      final padding = style.box.padding!.resolve(style.inheritedBox.direction!);
      expect(padding, direction == .rtl ? EdgeInsets.only(right: 16) : EdgeInsets.only(left: 16));
    }
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('前缀、快捷键与方框同列：缩窄后仍能读到标题、操作快捷键，放宽后恢复', (t) async {
    var copies = 0;
    final entries = [
      AndroidMenuItem(
        title: '复制名称',
        leading: Icons.folder,
        selected: true,
        shortcut: .copy,
        autofocus: true,
        onPressed: () => copies++,
      ),
      const AndroidMenuItem(title: '文件', selected: false),
    ];
    final shortcut = find.byKey(const ValueKey('menu-shortcut'));
    final check = find.byWidgetPredicate((w) => w is Icon && w.child == Icons.check_box);
    for (final width in [320.0, 232.0, 160.0, 120.0, 320.0]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          MediaQuery(
            data: const .new(textScaler: .linear(1.5)),
            child: SizedBox(
              width: width,
              child: AndroidMenu(items: entries),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(label('复制名称')).width, greaterThanOrEqualTo(48));
      expect(t.getRect(label('复制名称')).right, lessThan(t.getRect(check).left));
      expect(t.getCenter(check).dy, t.getCenter(label('复制名称')).dy);
      expect(shortcut, width == 320 ? findsOneWidget : findsNothing);
      if (width == 120) {
        await t.sendKeyDownEvent(.controlLeft);
        await t.sendKeyEvent(.keyC);
        await t.sendKeyUpEvent(.controlLeft);
        await t.pumpAndSettle();
        expect(copies, 1);
      }
    }
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('桌面级联保留 M2 皮肤与基础键盘，叶子命令先执行再关闭', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidMenu(
          onClose: () => log.add('close'),
          items: [
            AndroidMenuItem(
              title: '文件',
              autofocus: true,
              children: [AndroidMenuItem(title: '详情', onPressed: () => log.add('command'))],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final parent = tester.getRect(row('文件'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNWidgets(2));
    expect(tester.getTopLeft(row('详情')).dx, parent.right);
    expect(tester.getTopLeft(row('详情')).dy, parent.top);
    expect(tester.getSize(row('详情')).height, 48);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(log, ['command', 'close']);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('触屏原位展开与返回首行保留波纹和唯一标题，选择勾选不改变层级', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidMenu(
          items: [
            AndroidMenuItem(
              title: '排序',
              children: [
                AndroidMenuItem(title: '名称', selected: true),
                AndroidMenuItem(title: '大小'),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(label('排序'));
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNWidgets(2));
    expect(label('排序'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Icons.arrow_back), findsOneWidget);
    expect(tester.widget<Div>(row('名称')).semantics!.properties.checked, isTrue);
    await tester.tap(label('排序'));
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsOneWidget);
    expect(label('排序'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Icons.arrow_back), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('AndroidComponents 不会向同一子树的原生 Menu 注入品牌装饰器', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        const Row(
          mainAxisSize: .min,
          children: [
            Menu(items: [MenuItem(title: '基础')]),
            AndroidMenu(items: [AndroidMenuItem(title: '品牌')]),
          ],
        ),
      ),
    );
    final menus = tester.widgetList<Menu>(find.byType(Menu));
    expect(menus.first.itemBuilder, isNull);
    expect(menus.first.itemStyleBuilder, isNull);
    expect(menus.last.itemBuilder, AndroidMenuItem.decorate);
    expect(menus.last.itemStyleBuilder, AndroidMenuItem.styleFor);
    expect(tester.widget<Div>(row('品牌')).style?.fontSize, 16);
  });

  testWidgets('触屏端 M2 菜单不在波纹下补按压底色，实例声明仍有效', (tester) async {
    const custom = Color(0xff246810);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidMenu(
          items: [
            MenuItem(title: '仅波纹'),
            MenuItem(
              title: '自定义',
              style: const .new(onTap: .new(bgColor: custom)),
            ),
          ],
        ),
      ),
    );
    expect(tester.widget<Div>(row('仅波纹')).style?.onTap?.bgColor, isNull);
    expect(tester.widget<Div>(row('自定义')).style?.onTap?.bgColor, custom);
    final press = await tester.startGesture(tester.getCenter(row('仅波纹')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final wave = find.byWidgetPredicate(
      (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
    );
    expect(wave, findsOneWidget);
    await press.cancel();
    await tester.pumpAndSettle();
    expect(wave, findsNothing);
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('M2 菜单与基础弹出菜单共用入口预设的菜单尺寸', (tester) async {
    await tester.pumpWidget(AndroidTestHost.build(AndroidMenu(items: [MenuItem(title: '独立')])));
    expect(tester.getSize(find.byType(Menu)).width, 196);
    expect(tester.widget<Div>(row('独立')).style!.fontSize, 16);
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        PopupMenu(
          popupKey: popup,
          menus: [MenuItem(title: '基础')],
          menuBuilder: (context, items) => AndroidMenu.popup(context, items: items),
          child: SizedBox(width: 40, height: 40),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Menu)).width, 196);
    expect(tester.widget<Div>(row('基础')).style!.fontSize, 16);
  });

  testWidgets('RTL 返回箭头位于首行起始侧，返回后原前缀恢复且没有重复标题', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidMenu(
          items: [
            AndroidMenuItem(
              title: '更多',
              leading: Icons.edit,
              children: [AndroidMenuItem(title: '子项')],
            ),
          ],
        ),
        direction: .rtl,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(label('更多'));
    await tester.pumpAndSettle();
    final arrow = find.byWidgetPredicate((w) => w is Div && w.child == Icons.arrow_back);
    expect(arrow, findsOneWidget);
    expect(tester.getCenter(arrow).dx, greaterThan(tester.getCenter(label('更多')).dx));
    await tester.tap(label('更多'));
    await tester.pumpAndSettle();
    expect(arrow, findsNothing);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Icons.edit), findsOneWidget);
    expect(label('更多'), findsOneWidget);
  }, variant: TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('大字窄屏只为有内容的行分配尾列，显式统一列策略仍然优先', (tester) async {
    Widget scene([MenuStyle? style]) => AndroidTestHost.build(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: SizedBox(
          width: 264,
          child: AndroidMenu(
            style: style,
            items: const [
              AndroidMenuItem(title: '复制链接', leading: Icons.content_copy, shortcut: Shortcut.copy),
              AndroidMenuItem(title: '重命名', leading: Icons.edit, disabled: true),
              AndroidMenuItem(
                title: '排序方式',
                leading: Icons.sort,
                children: [AndroidMenuItem(title: '名称')],
              ),
            ],
          ),
        ),
      ),
      direction: .rtl,
    );
    double titleWidth(String title) =>
        tester.getSize(find.descendant(of: row(title), matching: find.byKey(const ValueKey('menu-title')))).width;
    await tester.pumpWidget(scene());
    await tester.pumpAndSettle();
    final copy = titleWidth('复制链接'), sort = titleWidth('排序方式');
    expect(titleWidth('重命名'), greaterThan(sort));
    expect(sort, greaterThanOrEqualTo(4 * 24));
    expect(find.byKey(const ValueKey('menu-trailing')), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-shortcut')), findsOneWidget);
    await tester.pumpWidget(scene(const MenuStyle(trailingPolicy: .auto, shortcutPolicy: .auto)));
    await tester.pumpAndSettle();
    expect(titleWidth('复制链接'), closeTo(copy - 36, .01));
    expect(titleWidth('排序方式'), lessThan(sort));
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
