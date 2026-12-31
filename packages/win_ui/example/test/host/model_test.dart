import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/host/folder.dart';
import 'package:win_example/src/host/machine.dart';
import 'package:win_example/src/host/monitor.dart';

import 'source.dart';

class _DelayedTypeSource extends TestMachine {
  final first = Completer<HostFileType?>();

  @override
  Future<HostFileType?> fileType(String extension) {
    icons++;
    return icons == 1 ? first.future : .value(null);
  }
}

void main() {
  late TestMachine source;

  setUp(() => source = TestMachine());
  tearDown(() => unawaited(source.updates.close()));

  testWidgets('本机位置按系统给出的路径导航；展开当前目录复用主列表，刷新不跟随联接', (t) async {
    final folder = HostFolder(source, reveal: HostPlace.downloads.name)..setVisible(true);
    addTearDown(folder.dispose);
    await t.pump();
    expect(folder.path, TestMachine.downloads);
    expect(source.reads, 1);
    const key = (origin: 'downloads', path: TestMachine.downloads);
    folder.expand(key);
    expect(source.reads, 1);
    expect(folder.children(key)!.single.name, '项目资料');
    final revision = folder.treeRevision;
    folder.search('txt');
    expect(folder.treeRevision, revision);
    expect(folder.children(key)!.single.name, '项目资料');
    source.onDirectory = (_) =>
        .value(const [.new('资料', 16, 0, 0), .new('目录联接', 0x410, 0, 0), .new('文档.txt', 0, 5, 0)]);
    folder.refresh();
    await t.pump();
    expect(folder.treeRevision, greaterThan(revision));
    expect(folder.children(key)!.single.name, '资料');
    expect(source.reads, 2);
    expect(source.watched, 1);
  });

  testWidgets('目录树只读取用户展开的一级，按挂载点取消，暂停和关闭不留下枚举', (t) async {
    final folder = HostFolder(source)..setVisible(true);
    await t.pump();
    final scans = <StreamController<List<HostEntry>>>[];
    source.onDirectory = (_) {
      final scan = StreamController<List<HostEntry>>();
      scans.add(scan);
      return scan.stream;
    };
    const root = (origin: 'drive', path: TestMachine.downloads);
    const sub = (origin: 'drive', path: r'D:\下载\资料');
    const other = (origin: 'drive', path: r'D:\下载记录');
    const alias = (origin: 'downloads', path: TestMachine.downloads);
    folder
      ..expand(root)
      ..expand(root);
    expect(source.reads, 1);
    scans.single.add(const [.new('资料', 16, 0, 0), .new('联接', 0x410, 0, 0)]);
    unawaited(scans.single.close());
    await t.pump();
    expect(folder.children(root)!.single.name, '资料');
    expect(source.reads, 1);
    folder
      ..expand(sub)
      ..expand(other)
      ..expand(alias)
      ..collapse(root);
    expect(scans[1].hasListener, isFalse);
    expect(scans[2].hasListener, isTrue);
    expect(scans[3].hasListener, isTrue);
    scans[2].addError(const MachineProblem('无法访问'));
    await t.pump();
    expect(folder.unavailable(other), isTrue);
    expect(folder.error, isNull);
    folder.setVisible(false);
    expect(scans.every((s) => !s.hasListener), isTrue);
    folder.setVisible(true);
    await t.pump();
    expect(source.reads, 5);
    expect(scans.last.hasListener, isTrue);
    folder.dispose();
    expect(scans.every((s) => !s.hasListener), isTrue);
    for (final scan in scans) {
      if (!scan.isClosed) unawaited(scan.close());
    }
  });

  testWidgets('未显示时零读取；切换目录取消旧分页、释放订阅，并保持前进后退栈', (t) async {
    final folder = HostFolder(source);
    addTearDown(folder.dispose);
    expect(source.roots, 0);
    folder.setVisible(true);
    await t.pump();
    expect(folder.locations, hasLength(9));
    final pending = StreamController<List<HostEntry>>();
    source.onDirectory = (_) => pending.stream;
    folder.open(TestMachine.downloads);
    pending.add(TestMachine.files);
    await t.pump();
    expect(folder.rows, hasLength(6));
    expect(source.watched, 1);
    source.onDirectory = (_) => .value([const .new('新目录', 16, 0, 0)]);
    folder.open(r'C:\文档');
    expect(pending.hasListener, isFalse);
    pending.add(TestMachine.files);
    unawaited(pending.close());
    await t.pump();
    expect(folder.rows.single.name, '新目录');
    expect(source.watched, 1);
    expect(folder.open(r'\\server\share'), isFalse);
    folder.back();
    expect(folder.path, TestMachine.downloads);
    folder.forward();
    expect(folder.path, r'C:\文档');
    folder.up();
    expect(folder.path, 'C:\\');
    folder.up();
    await t.pump();
    expect(folder.path, isNull);
    expect(source.watched, 0);
    expect(source.roots, 2);
  });

  testWidgets('监视变化合并刷新，保留仍存在的选区；最小化时停订，恢复后补读', (t) async {
    final folder = HostFolder(source)..setVisible(true);
    addTearDown(folder.dispose);
    folder.open(TestMachine.downloads);
    await t.pump();
    folder.selected = '使用说明.txt';
    for (var i = 0; i < 25; i++) {
      source.updates.add(null);
    }
    await t.pump();
    await t.pump(const .new(milliseconds: 349));
    expect(source.reads, 1);
    await t.pump(const .new(milliseconds: 1));
    expect(source.reads, 2);
    expect(folder.selected, '使用说明.txt');
    folder.setVisible(false);
    await t.pump();
    expect(source.watched, 0);
    source.updates.add(null);
    await t.pump(const .new(seconds: 1));
    expect(source.reads, 2);
    source.onDirectory = (_) => .value([]);
    folder.setVisible(true);
    await t.pump();
    expect(source.reads, 3);
    expect(folder.selected, isNull);
    expect(folder.rows, isEmpty);
    expect(source.watched, 1);
  });

  testWidgets('权限错误不继续监视、不复用旧数据；可用 F5 重试', (t) async {
    final folder = HostFolder(source)..setVisible(true);
    addTearDown(folder.dispose);
    folder.open(TestMachine.downloads);
    await t.pump();
    source.onDirectory = (_) => .error(const MachineProblem('访问被拒绝'));
    folder.refresh();
    await t.pump();
    expect(folder.error, '访问被拒绝');
    expect(folder.rows, isEmpty);
    expect(source.watched, 0);
    source.onDirectory = null;
    folder.refresh();
    await t.pump();
    expect(folder.error, isNull);
    expect(source.watched, 1);
  });

  testWidgets('搜索、隐藏、排序只在内存里进行；重复文件类型只请求一次', (t) async {
    final folder = HostFolder(source)..setVisible(true);
    addTearDown(folder.dispose);
    folder.open(TestMachine.downloads);
    await t.pump();
    folder.search('.TXT');
    expect(folder.rows, hasLength(1));
    folder.toggleHidden();
    expect(folder.rows, hasLength(2));
    folder.sort(.size, false);
    expect(folder.rows.first.name, '使用说明.txt');
    final pending = folder.typeOf('.txt');
    expect(pending, isA<Future<HostFileType?>>());
    expect(folder.typeOf('.txt'), same(pending));
    await t.pump();
    // 虚拟行离开后重新挂载，首帧就有类型，不再订阅已经完成的 Future。
    expect(folder.typeOf('.txt'), isA<HostFileType>().having((type) => type.name, '类型', '文本文档'));
    expect(source.icons, 1);
    expect(source.reads, 1);
  });

  test('文件类型的空结果也可同步复用，被淘汰的请求晚到不能覆盖新结果', () async {
    final delayed = _DelayedTypeSource();
    addTearDown(delayed.updates.close);
    final folder = HostFolder(delayed);
    addTearDown(folder.dispose);
    final old = folder.typeOf('.txt');
    for (var i = 0; i < 128; i++) {
      await folder.typeOf('.ext$i');
    }
    expect(await folder.typeOf('.txt'), isNull);
    delayed.first.complete(const .new('旧结果', null));
    await old;
    expect(folder.typeOf('.txt'), isNull);
    expect(delayed.icons, 130);
  });

  testWidgets('万条分页只发布首屏与最终结果，连续筛选不重读目录或预取图标', (t) async {
    source.onDirectory = (_) => .fromIterable([
      for (var page = 0; page < 40; page++) [for (var i = 0; i < 256; i++) .new('File-${page * 256 + i}.txt', 0, i, 0)],
    ]);
    final folder = HostFolder(source)..setVisible(true);
    addTearDown(folder.dispose);
    final sizes = <int>[];
    folder.addListener(() => sizes.add(folder.rows.length));
    folder.open(TestMachine.downloads);
    await t.pump();
    expect(sizes, [0, 256, 10240]);
    for (final filter in ['file-', 'file-10', 'file-1023', 'file-10239']) {
      folder.search(filter);
    }
    expect(folder.rows.single.name, 'File-10239.txt');
    folder.sort(.size, false);
    folder.search('');
    expect(folder.rows.first.bytes, 255);
    expect(source.reads, 1);
    expect(source.icons, 0);
  });

  test('总 CPU 用非空闲计数，进程 CPU 使用整机分母；PID 复用和网卡变化不跨样本做差', () {
    final first = TestMachine.snapshot(1);
    final frame = HostFrame.between(first, TestMachine.snapshot(3));
    expect(frame.usage.cpu, 17);
    expect(frame.usage.ram, 43.75);
    expect(frame.processes.first.cpu, 4);
    expect(frame.processes.first.read, 10240);
    expect(frame.processes.first.write, 4096);
    expect(frame.usage.received, 30720);
    expect(frame.usage.sent, 16384);
    expect(frame.processes.last.cpu, isNull);
    final replaced = HostFrame.between(first, TestMachine.snapshot(2, start: 999, adapters: 8));
    expect(replaced.processes.first.cpu, isNull);
    expect(replaced.processes.first.read, isNull);
    expect(replaced.usage.received, isNull);
    expect(replaced.usage.diskRead, isNotNull);
    expect(HostFrame.between(first, first).usage.cpu, isNull);
    expect(HostFrame.between(first, TestMachine.snapshot(0)).usage.sent, isNull);
    expect(HostFrame.between(null, first).usage.diskRead, isNull);
  });

  testWidgets('慢采样不会重叠；不可见时丢弃在途结果，恢复只补一次，不跨暂停期计算差值', (t) async {
    final pending = Completer<MachineSample>();
    source.onSample = (_) => pending.future;
    final monitor = HostMonitor(source);
    addTearDown(monitor.dispose);
    monitor.setVisible(true);
    await t.pump(const .new(seconds: 5));
    expect(source.samples, 1);
    monitor.setVisible(false);
    monitor.setVisible(true);
    source.onSample = null;
    pending.complete(TestMachine.snapshot(1));
    await t.pump();
    expect(source.samples, 2);
    expect(monitor.frame!.usage.cpu, isNull);
    await t.pump(const .new(seconds: 1));
    expect(monitor.frame!.usage.cpu, 17);
    monitor.togglePause();
    await t.pump(const .new(seconds: 5));
    expect(source.samples, 3);
    unawaited(monitor.refresh());
    await t.pump();
    expect(source.samples, 4);
    monitor.togglePause();
    await t.pump();
    expect(monitor.frame!.usage.cpu, isNull);
    expect(monitor.series((v) => v.cpu), hasLength(60));
    expect(monitor.series((v) => v.cpu).last.isNaN, isTrue);
    monitor.setVisible(false);
    await t.pump(const .new(seconds: 4));
    expect(source.samples, 5);
  });

  testWidgets('同一秒的手动刷新不挤掉历史点，跨过的秒数以空档占位', (t) async {
    source.onSample = (i) async => TestMachine.snapshot(i <= 2 ? 1 : 5);
    final monitor = HostMonitor(source)..setVisible(true);
    await t.pump();
    unawaited(monitor.refresh());
    await t.pump();
    expect(monitor.phase, 1);
    unawaited(monitor.refresh());
    await t.pump();
    final values = monitor.series((v) => v.ram);
    expect(values.where((n) => n.isFinite), hasLength(2));
    expect(values[55].isFinite && values[59].isFinite, isTrue);
    expect(values.sublist(56, 59).every((n) => n.isNaN), isTrue);
    monitor.dispose();
  });

  testWidgets('采样失败不会伪造值，下一次采样能自动恢复，关闭后不再发请求', (t) async {
    source.onSample = (_) => .error(const MachineProblem('系统忙'));
    final monitor = HostMonitor(source)..setVisible(true);
    await t.pump();
    expect(monitor.error, '系统忙');
    expect(monitor.frame, isNull);
    source.onSample = null;
    await t.pump(const .new(seconds: 1));
    expect(monitor.error, isNull);
    expect(monitor.frame!.usage.cpu, isNull);
    monitor.dispose();
    await t.pump(const .new(seconds: 3));
    expect(source.samples, 2);
  });
}
