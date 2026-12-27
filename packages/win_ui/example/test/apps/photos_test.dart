import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/photos.dart';
import 'package:win_example/src/desktop/device.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/desktop/wallpaper.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late DesktopSession s;
  late FileStore fs;
  late AppInstance photos;
  late Entry mountain;
  Finder action(String label) => find.byWidgetPredicate((w) => w is WinButton && w.child == label);
  Future<void> setup(WidgetTester t, {bool narrow = false, bool fromFile = false}) async {
    d = DeskHarness(t, (s, i) => i.app == .explorer ? ExplorerApp.open(s, i) : PhotosApp.open(s, i), dark: narrow);
    await d.mount(size: narrow ? const Size(320, 348) : const Size(1140, 752), scale: narrow ? 2 : 1);
    s = d.session;
    fs = s.files;
    mountain = fs.resolve(r'图片\壁纸\暮色山谷.jpg')!;
    if (fromFile) {
      s.openEntry(mountain);
    } else {
      s.launch(.photos);
    }
    photos = s.running(.photos).single;
    await d.settle();
  }

  Future<void> hit(String name) => d.click(d.key('photo-$name'));
  Future<void> choose(String label) async {
    await hit('more');
    final entries = d.t.widget<WinMenuButton>(d.key('photo-more')).getItems!();
    final item = entries.singleWhere((e) => e.title == label);
    expect(item.disabled, false);
    await d.press(.escape);
    item.onPressed!();
    await d.settle();
  }

  testWidgets('图库搜索与收藏按文件身份更新，重命名保持缩放，旋转后可定位原文件', (t) async {
    await setup(t);
    await d.save('photos-library');
    await hit('folders');
    await d.click(d.key('album-${mountain.parent!.id}'));
    await d.save('photos-folder');
    await hit('folder-up');
    await hit('collection');
    await d.press(.keyF, ctrl: true);
    await d.type('暮色');
    expect(DeskLabels.text('1 张'), findsOne);
    await d.click(d.key('picture-${mountain.id}'));
    expect(photos.file, mountain);
    await hit('like');
    await d.save('photos-mountain');
    await hit('zoom-in');
    expect(DeskLabels.text('125%'), findsOne);
    fs.rename(mountain, '远山.jpg');
    await d.settle();
    expect(photos.window.title, '照片 - 远山.jpg');
    expect(DeskLabels.text('125%'), findsOne);
    await d.press(.keyR, ctrl: true);
    expect(
      t
          .widget<RotatedBox>(find.descendant(of: find.byType(WinZoomView), matching: find.byType(RotatedBox)))
          .quarterTurns,
      1,
    );
    await hit('back');
    await hit('end-search');
    await hit('favorites');
    expect(DeskLabels.text('1 张'), findsOne);
    await d.click(d.key('picture-${mountain.id}'));
    await hit('info');
    await d.save('photos-info');
    expect(DeskLabels.text('1600 × 900'), findsOne);
    await hit('locate');
    final model = t.widget<ExplorerApp>(find.byType(ExplorerApp)).model;
    expect(model.selected, [mountain]);
  });

  testWidgets('关联启动和幻灯片在最小化、暂停时不跳页，回复后按当前文件夹前进', (t) async {
    await setup(t, fromFile: true);
    await d.press(.arrowRight);
    expect(photos.file!.name, '海岸线.jpg');
    await d.press(.arrowLeft);
    expect(photos.file, mountain);
    await d.press(.f5);
    await d.save('photos-slides');
    photos.window.minimize();
    await t.pump(const Duration(seconds: 15));
    expect(photos.file, mountain);
    photos.window.activate();
    await d.settle();
    await t.pump(const Duration(seconds: 4));
    expect(photos.file!.name, '海岸线.jpg');
    await hit('pause');
    await t.pump(const Duration(seconds: 10));
    expect(photos.file!.name, '海岸线.jpg');
    await hit('pause');
    await d.press(.escape);
    expect(d.key('photo-back'), findsOne);
    await t.pump(const Duration(seconds: 6));
    expect(photos.file!.name, '海岸线.jpg');
  });

  testWidgets('设置两种背景；回收后只撤销自己的删除，不覆盖另一窗口的操作', (t) async {
    await setup(t, fromFile: true);
    await choose('设为桌面背景');
    await choose('设为锁屏界面');
    expect(s.prefs.wallpaper, Wallpaper.dusk);
    expect(s.prefs.lockWallpaper, Wallpaper.dusk);
    await d.press(.delete);
    await d.press(.escape);
    expect(mountain.inTrash, false);
    await hit('delete');
    await d.click(action('删除'));
    expect(mountain.inTrash, true);
    expect(photos.file!.name, '海岸线.jpg');
    final other = fs.create(fs.documents, name: '会后记录');
    await d.settle();
    await hit('undo');
    expect(photos.file, mountain);
    expect(fs.available(other), true);
    expect(mountain.inTrash, false);
    fs.recycleItems([mountain.parent!]);
    await d.settle();
    expect(photos.file, isNull);
    expect(d.key('photo-open'), findsOne);
  });

  testWidgets('相机权限撤回时不给出预览，示例帧可按 PNG 原生尺寸浏览', (t) async {
    await setup(t);
    s.device.change(() => s.device.denied[DeviceAccess.camera]!.add(.photos));
    await hit('camera');
    expect(action('打开设置'), findsOne);
    expect(s.device.lastAccess, isEmpty);
    await d.press(.escape);
    s.device.change(() => s.device.denied[DeviceAccess.camera]!.clear());
    await hit('camera');
    expect(s.device.lastAccess.values.single, s.now());
    await d.save('photos-camera');
    await hit('shutter');
    // 引擎的 PNG 编码不受测试时钟控制。只等真实编码，不推迟任意 UI 断言。
    for (var i = 0; i < 60 && photos.file == null; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pump();
    }
    expect(photos.file, isNotNull);
    final item = photos.file!;
    expect(item.parent, fs.pictures);
    expect(fs.undoLabel, '撤销保存照片');
    expect(WallpaperPicture.dimensions(item), const Size(1600, 900));
    await d.settle();
    await d.save('photos-shot');
    await choose('设为桌面背景');
    fs.recycleItems([item]);
    expect(s.prefs.desktopPng, same(item.png));
    expect(s.prefs.wallpaper, Wallpaper.custom);
  });

  testWidgets('窄屏高倍率支持键盘缩放、信息覆盖与搜索', (t) async {
    await setup(t, narrow: true, fromFile: true);
    await hit('zoom-in');
    await d.press(.keyI);
    await d.save('photos-narrow-info');
    await d.press(.escape);
    await hit('back');
    await hit('search');
    await d.type('Windows');
    expect(DeskLabels.text('1 张'), findsOne);
    await d.save('photos-narrow-search');
    await d.press(.escape);
    expect(d.key('photo-search'), findsOne);
  });
}
