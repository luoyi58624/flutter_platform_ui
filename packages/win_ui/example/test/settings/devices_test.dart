import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/device.dart';
import 'package:win_example/src/explorer/model.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  testWidgets('设备配对更新托盘播放列表，断开、重新连接、删除分别改变音频端点', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .bluetooth);
    final device = d.session.device;
    final name = Peripheral.headset.nameOnDevice;
    expect(device.outputs, isNot(contains(name)));
    await d.hit(d.key('bluetooth'));
    await d.hit(d.key('add-device'));
    await d.save('settings-pair');
    await d.click(d.key('pair-headset'));
    expect(device.connected(.headset), isTrue);
    await d.save('settings-devices');
    await d.click(d.key('tray-volume'));
    await d.click(d.key('tray-output'));
    await d.save('tray-devices');
    await d.click(d.key('tray-output-$name'));
    expect(device.activeOutput, name);
    await d.press(.escape);
    await d.hit(d.command('断开连接'));
    expect(device.paired, contains(Peripheral.headset));
    expect(device.activeOutput, isNot(name));
    await d.hit(d.command('连接'));
    expect(device.activeOutput, name);
    await d.hit(d.command('删除设备'));
    await d.click(d.command('是'));
    expect(device.paired, isNot(contains(Peripheral.headset)));
    expect(device.output, device.outputs.first);
    await d.go(.sound);
    expect(DeskLabels.text(name), findsNothing);
  });

  testWidgets('发现打印机、变更默认、输出本地测试页和删除后回退', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .printers);
    await d.hit(d.key('add-printer'));
    await d.click(d.key('pair-printer'));
    await d.hit(d.command('设为默认值'));
    await d.hit(d.command('打印测试页'));
    final fs = d.session.files;
    final device = d.session.device;
    expect(device.printer, Peripheral.printer.nameOnDevice);
    expect(fs.documents.children.last.text, contains(device.printer));
    await d.save('settings-printers');
    await d.hit(d.command('删除设备'));
    await d.click(d.command('是'));
    expect(device.printer, device.printers.first);
    expect(device.connected(.printer), isFalse);
  });

  testWidgets('移动存储询问允许取消，断开卡后旧资源管理器回退且已复制的图片可用', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .autoplay);
    final fs = d.session.files;
    expect(fs.resolve('E:'), isNull);
    await d.choose('autoplay-card', MediaAction.ask);
    await d.hit(d.key('insert-card'));
    await d.press(.escape);
    expect(d.session.running(.explorer), isEmpty);
    expect(fs.resolve('E:'), fs.card);
    expect(() => fs.create(fs.card), throwsA(isA<FileProblem>()));
    final model = ExplorerModel(fs, d.session.prefs, start: fs.card);
    addTearDown(model.dispose);
    final source = model.rows.first;
    final copied = fs.transfer([source], fs.pictures, move: false).single;
    await d.settle();
    await d.hit(d.key('insert-card'));
    expect(model.folder, model.home);
    expect(fs.available(source), isFalse);
    expect(fs.available(copied), isTrue);
    expect(fs.resolve('E:'), isNull);
    await d.hit(d.key('insert-card'));
    await d.click(d.command('打开'));
    expect(d.session.running(.explorer).single.file, fs.card);
    expect(fs.available(source), isTrue);
  });

  testWidgets('关联手机、输入建议以及单击打开选项可通过真实按键操作', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .phone);
    await d.click(d.command('打开蓝牙'));
    await d.click(d.key('link-phone'));
    await d.type('演示终端', enter: true);
    expect(d.session.device.linkedPhone, '演示终端');
    await d.save('settings-phone');
    await d.click(d.command('发送测试通知'));
    expect(d.session.alerts.value.first.title, '演示终端');
    await d.go(.mouse);
    await d.click(d.key('通过单击打开项目'));
    expect(d.session.prefs.singleClick, isTrue);
    await d.go(.typing);
    await d.click(d.key('typing-test'));
    await d.type('windwos');
    await d.hit(d.link('你是不是要找：Windows'));
    expect(t.widget<WinInput>(d.key('typing-test')).value, 'Windows');
    await d.hit(d.key('在我键入内容时显示文本建议'));
    await d.click(d.key('typing-test'));
    await d.type('文件');
    await d.hit(d.link('文件资源管理器'));
    expect(t.widget<WinInput>(d.key('typing-test')).value, '文件资源管理器');
  });

  testWidgets('设备页两倍字号下不裁切且窄窗的展开命令可以换行', (t) async {
    final d = SettingsDesk(t, dark: true);
    await d.setup(page: .bluetooth, size: const Size(320, 354), scale: 2);
    d.session.prefs.setBluetooth(true);
    final device = d.session.device;
    for (final item in Peripheral.values) {
      device.pair(item, true);
    }
    await d.settle();
    for (final page in SettingPage.values.where((p) => p.group == .devices || p.group == .phone)) {
      await d.go(page);
      if (page == .bluetooth) {
        await d.hit(DeskLabels.text(Peripheral.keyboard.nameOnDevice));
        await d.reveal(d.command('断开连接'));
        await d.save('settings-narrow-device');
      }
      if (page == .printers) {
        await d.hit(DeskLabels.text(Peripheral.printer.nameOnDevice));
        await d.reveal(d.command('设为默认值'));
      }
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
  });
}
