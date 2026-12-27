import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/tasks/catalog.dart';
import 'package:win_example/src/tasks/model.dart';
import 'package:win_example/src/tasks/resource_data.dart';
import 'package:win_example/src/tasks/system.dart';
import 'package:win_example/src/ui.dart';

void main() {
  late DesktopSession session;
  late TaskMonitor model;
  late DateTime clock;
  setUp(() {
    clock = DateTime(2026, 12, 25, 15, 30);
    session = DesktopSession(
      clock: () => clock,
      buildContent: (_, _) => const WindowContent(child: SizedBox()),
    );
    model = TaskMonitor(session);
  });
  tearDown(() {
    model.dispose();
    session.dispose();
  });

  test('窗口打开时实时加入；组合并按身份聚合资源，退出一项不连带结束同应用新窗口', () {
    expect(model.apps, isEmpty);
    final a = session.launch(.explorer);
    final b = session.launch(.explorer, newWindow: true);
    final row = model.apps.single;
    expect(row.id, DeskApp.explorer);
    expect(row.name, '文件资源管理器 (2)');
    expect(row.members.first.window, same(a));
    expect(row.members.last.window, same(b));
    expect(row.usage.memory, row.first.usage.memory + row.members.last.usage.memory);
    final single = TaskRow.single(row.first, child: true);
    expect(model.end(single), isTrue);
    expect(a.closed, isTrue);
    expect(b.closed, isFalse);
    final other = session.launch(.explorer, newWindow: true);
    expect(model.end(single), isFalse);
    expect(model.end(row), isTrue);
    expect(other.closed, isFalse);
    expect(model.apps.single.name, '文件资源管理器');
  });

  test('服务停止、启动、重启使用不同 PID；旧命令和受保护进程均不可误杀', () {
    const service = TaskService.spooler;
    final initial = model.pidFor(service);
    final row = model.roots.singleWhere((e) => e.id == initial);
    expect(model.end(row), isTrue);
    expect(model.pidFor(service), isNull);
    expect(model.setService(service, true), isTrue);
    final current = model.pidFor(service);
    expect(current, isNot(initial));
    expect(model.setService(service, true, restart: true), isTrue);
    expect(model.pidFor(service), isNot(current));
    expect(model.end(row), isFalse);
    expect(model.setService(.event, false), isFalse);
    expect(model.end(model.roots.firstWhere((p) => p.id == 4), force: true), isFalse);
    expect(model.processes.map((p) => p.pid).toSet(), hasLength(model.processes.length));
    final worker = model.roots.firstWhere((p) => p.group == .background && !p.locked);
    model.end(worker);
    final next = TaskMonitor(session);
    addTearDown(next.dispose);
    expect(next.processes.any((p) => p.pid == worker.id), isFalse);
    expect(next.pidFor(service), model.pidFor(service));
  });

  test('两个监视器在暂停时仍同步进程身份，服务重启后移除陈旧 PID，关闭后不接收通知', () {
    final other = TaskMonitor(session);
    final report = ResourceReport(other);
    other.addListener(report.sync);
    const service = TaskService.spooler;
    final pid = other.pidFor(service)!;
    report.toggle([pid], true);
    expect(report.rows(.services).single.key, pid);
    expect(model.setService(service, true, restart: true), isTrue);
    expect(report.checked, isEmpty);
    expect(other.tick, 0);
    final fresh = other.pidFor(service);
    expect(fresh, isNot(pid));
    expect(report.rows(.services).any((row) => row.key == fresh), isTrue);
    final worker = model.roots.firstWhere((r) => r.group == .background && !r.locked);
    expect(model.end(worker), isTrue);
    expect(other.processes.any((p) => p.pid == worker.first.pid), isFalse);
    other.dispose();
    expect(model.setService(service, false), isTrue);
  });

  test('按 PID 筛选模块和文件句柄，内存分区、工作集、磁盘读写、网络收发都能回算', () {
    final window = session.launch(.explorer, file: session.files.documents);
    final report = ResourceReport(model);
    model.addListener(report.sync);
    final pid = (window.id as AppInstance).pid;
    expect(report.rows(.handles), isEmpty);
    report.handleQuery = session.files.documents.path.toUpperCase();
    expect(report.rows(.handles).single.key, (pid, 'File'));
    report.toggle([pid], true);
    expect(report.rows(.modules).every((row) => row.process?.pid == pid), isTrue);
    report.toggle([pid], false);
    model.sample(.low);
    final m = report.physical;
    expect(m.reserved + m.used + m.modified + m.standby + m.free, TaskMonitor.installed);
    for (final section in MonitorSection.values) {
      final rows = report.rows(section);
      expect(rows.map((row) => row.key).toSet(), hasLength(rows.length));
      for (final row in rows) {
        expect(row.values, hasLength(section.columns.length));
        final cells = row.values;
        if (section == .memory) expect(cells[4], (cells[5] as int) + (cells[6] as int));
        if (section == .network || section == .disk) expect(cells[4], (cells[2] as int) + (cells[3] as int));
      }
    }
    expect(
      report.rows(.network).fold<int>(0, (sum, row) => sum + (row.values.last as int)),
      closeTo((model.latest.sent + model.latest.received) * 125000, 1),
    );
    expect(
      report.rows(.disk).fold<int>(0, (sum, row) => sum + (row.values.last as int)),
      closeTo(model.latest.diskMBps * 1048576, model.processes.length * .5),
    );
    for (var i = 0; i < 10; i++) {
      model.sample(.normal);
      final dataBytes = report
          .rows(.files)
          .where((row) => row.values[2].toString().startsWith('D:'))
          .fold<int>(0, (sum, row) => sum + (row.values[5] as int));
      final sample = model.latest;
      expect(dataBytes, closeTo(sample.transfer(.dataDisk) * 1048576, 1));
      expect(sample.diskMBps, closeTo(sample.transfer(.systemDisk) + sample.transfer(.dataDisk), .000001));
      expect(sample.frequency, inInclusiveRange(1.4, 4.3));
    }
    session.prefs.setAirplane(true);
    expect(report.rows(.connections), isEmpty);
  });

  test('服务启动类型在虚拟重启后保留，禁用不会中断当前服务，受保护项不变', () {
    final system = model.system;
    expect(system.setStartType(.audio, .disabled), isTrue);
    expect(model.pidFor(.audio), isNotNull);
    expect(model.setService(.audio, true, restart: true), isFalse);
    expect(system.setStartType(.time, .auto), isTrue);
    expect(system.setStartType(.spooler, .manual), isTrue);
    expect(system.setStartType(.event, .disabled), isFalse);
    system.reboot();
    expect(model.pidFor(.audio), isNull);
    expect(model.pidFor(.time), isNotNull);
    expect(model.pidFor(.spooler), isNull);
    expect(model.pidFor(.event), isNotNull);
    expect(system.startType(.audio), ServiceStart.disabled);
    expect(model.setService(.audio, true), isFalse);
    expect(model.setService(.spooler, true), isTrue);
    expect(system.startType(.spooler), ServiceStart.manual);
  });

  test('按 PID 设置优先级与亲和性约束只影响目标任务，关闭、重启时清理策略', () {
    final system = model.system;
    final w = session.launch(.edge);
    final pid = (w.id as AppInstance).pid;
    double cpu() => model.processes.firstWhere((p) => p.pid == pid).usage.cpu;
    final original = cpu();
    expect(model.configure(pid, priority: .high), isTrue);
    expect(cpu(), greaterThan(original));
    expect(model.configure(pid, mask: 0), isFalse);
    expect(model.configure(pid, mask: 1 << TaskMonitor.cores), isFalse);
    expect(model.configure(4, priority: .high), isFalse);
    expect(model.configure(pid, mask: 4), isTrue);
    expect(system.policy(pid).processors, 'CPU 2');
    expect(cpu(), lessThan(original));
    expect(system.policy(pid).priority, TaskPriority.high);
    w.close();
    expect(system.policy(pid).mask, ProcessPolicy.all);
    expect(model.configure(pid, mask: 1), isFalse);
    final previous = model.pidFor(.audio)!;
    expect(model.configure(previous, mask: 7), isTrue);
    expect(model.setService(.audio, true, restart: true), isTrue);
    expect(system.policy(previous).mask, ProcessPolicy.all);
    expect(system.policy(model.pidFor(.audio)!).mask, ProcessPolicy.all);
  });

  test('切换相关性只迁移所属核心的负载，旧曲线不回写，单核饱和也能从逻辑处理器回算总表', () {
    final id = session.launch(.edge).id as AppInstance;
    model.sample(.normal);
    expect(model.configure(id.pid, mask: 1), isTrue);
    final onFirst = model.latest.processors;
    final share = model.processes.firstWhere((p) => p.pid == id.pid).usage.cpu * TaskMonitor.cores;
    expect(model.configure(id.pid, mask: 32), isTrue);
    final onSixth = model.latest.processors;
    expect(onFirst[0] - onSixth[0], closeTo(share, .00001));
    expect(onSixth[5] - onFirst[5], closeTo(share, .00001));
    expect(onSixth[3], closeTo(onFirst[3], .00001));
    model.sample(.normal);
    model.configure(id.pid, mask: ProcessPolicy.all);
    expect(model.history[59].processors, onSixth);
    for (var i = 0; i < 60; i++) {
      final app = session.launch(.photos, newWindow: true).id as AppInstance;
      model.configure(app.pid, mask: 1);
    }
    for (var i = 0; i < 12; i++) {
      model.sample(.normal);
    }
    expect(model.history.last.processors.first, closeTo(100, .0001));
    for (final sample in model.history) {
      expect(sample.processors.length, TaskMonitor.cores);
      expect(sample.processors, everyElement(inInclusiveRange(0, 100)));
      expect(sample.processors.reduce((a, b) => a + b) / TaskMonitor.cores, closeTo(sample.cpu, .00001));
    }
  });

  test('不同速率均维持 60 秒数据，暂停只冻结采样，飞行模式同时归零所有网络计数', () {
    final start = model.latest;
    expect(model.history, hasLength(61));
    model.sample(.high);
    expect(model.tick, 0);
    model.sample(.high);
    expect(model.tick, 1);
    model.sample(.low);
    expect(model.tick, 5);
    final now = model.latest;
    expect(now, isNot(same(start)));
    model.sample(.paused);
    expect(model.latest, same(now));
    model.sample(.paused, manual: true);
    expect(model.tick, 6);
    for (var i = 0; i < 130; i++) {
      model.sample(.normal);
    }
    expect(model.history, hasLength(61));
    for (final resource in Resource.values) {
      expect(
        model.series(resource),
        everyElement(inInclusiveRange(0, resource == Resource.memory ? TaskMonitor.usable : 100)),
      );
    }
    expect(model.cpuSeries(0), isNot(model.cpuSeries(1)));
    expect(model.latest.received, greaterThan(0));
    session.prefs.setAirplane(true);
    expect(model.latest.received + model.latest.sent, 0);
    expect(model.processes.every((p) => p.usage.network == 0), isTrue);
  });

  test('关闭后的累计时长和仍打开窗口分别计入，删除历史以执行时点为新起点', () {
    final a = session.launch(.notepad);
    clock = clock.add(const Duration(seconds: 8));
    final b = session.launch(.notepad, newWindow: true);
    clock = clock.add(const Duration(seconds: 4));
    expect(session.appDuration(.notepad).inSeconds, 16);
    a.close();
    expect(session.appDuration(.notepad).inSeconds, 16);
    session.clearUsage();
    expect(session.appDuration(.notepad), Duration.zero);
    expect(session.launches, isEmpty);
    clock = clock.add(const Duration(minutes: 3));
    b.close();
    expect(session.appDuration(.notepad), const Duration(minutes: 3));
    expect(model.upTime.inSeconds, 192);
  });

  test('拖动不重算，窗口名称和最小化状态变化实时反映；不会绕开普通关闭拦截', () {
    final window = session.launch(.notepad);
    var n = 0;
    model.addListener(() => n++);
    window.setBounds(const Rect.fromLTWH(100, 120, 530, 400));
    expect(n, 0);
    window.title = '文档 - 记事本';
    expect(n, 1);
    expect(model.apps.single.first.title, '文档 - 记事本');
    window.minimize();
    expect(n, 2);
    session.instances.single.mayClose = () => false;
    expect(model.end(model.apps.single), isFalse);
    expect(model.end(model.apps.single, force: true), isTrue);
    expect(n, 3);
  });

  test('相同应用的多个实例超过物理容量后，进程各项与总表仍保持一致且非负', () {
    for (var i = 0; i < 62; i++) {
      session.launch(.photos, newWindow: true);
    }
    final all = model.processes.fold(const Usage(), (a, b) => a + b.usage);
    expect(model.latest.cpu, closeTo(all.cpu, .001));
    expect(model.latest.memory, closeTo(all.memory + 3576, .001));
    expect(all.cpu, lessThanOrEqualTo(100.0001));
    expect(all.gpu, lessThanOrEqualTo(100.0001));
    expect(model.apps.single.members, hasLength(62));
  });
}
