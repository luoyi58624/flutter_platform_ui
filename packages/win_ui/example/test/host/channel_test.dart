import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart' show MethodCall, MethodChannel, PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/host/control.dart';
import 'package:win_example/src/host/machine.dart';
import 'package:win_example/src/host/windows.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('win_example/host');
  const source = WindowsMachine();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <(String, Object?)>[];
  late Future<Object?> Function(MethodCall) answer;

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) {
      calls.add((call.method, call.arguments));
      return answer(call);
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('本地盘符和 Unicode 路径；不接收设备、共享、相对路径和数据流', () async {
    expect(LocalPath.parse('d:/下载/'), r'D:\下载');
    expect(LocalPath.parse('c:'), 'C:\\');
    expect(LocalPath.parent(r'D:\下载'), 'D:\\');
    expect(LocalPath.parent('D:\\'), isNull);
    expect(LocalPath.child('D:\\', '文档'), r'D:\文档');
    for (final bad in [
      '',
      r'C:relative',
      r'\\server\share',
      r'\\?\C:',
      r'C:\x:stream',
      r'D:\.',
      r'D:\..\x',
      r'D:\\x',
    ]) {
      await expectLater(source.directory(bad), emitsError(isA<MachineProblem>()));
    }
    expect(calls, isEmpty);
  });

  test('按需解码磁盘、已知目录及文件类型，扩展名以外的内容不传给 Shell', () async {
    answer = (call) async => switch (call.method) {
      'locations' => [
        ['C:\\', 'drive', '系统', 40000000000, 20000000000],
        [r'D:\用户\下载', 'downloads'],
      ],
      'fileType' => [
        '文本文档',
        Uint8List.fromList([137, 80]),
      ],
      _ => fail('未预期的方法'),
    };
    final locations = await source.locations();
    expect(locations.first.name, '系统 (C:)');
    expect(locations.first.free, 20000000000);
    expect(locations.last.name, '下载');
    const entry = HostEntry('资料.更新.TXT', 0x403, 3, 0);
    expect(entry.hidden && entry.reparse && entry.readOnly, isTrue);
    expect(entry.extension, '.txt');
    expect(const HostEntry('资料.TXT', 0x10, 0, 0).extension, isEmpty);
    final type = await source.fileType(entry.extension);
    expect(type!.name, '文本文档');
    expect(type.png, [137, 80]);
    expect(calls.last, ('fileType', '.txt'));
  });

  test('连续分页和提前取消都释放游标，不额外读取下一页', () async {
    answer = (call) async => switch (call.method) {
      'directory' => [
        12,
        [
          ['文件夹', 16, 0, 1],
        ],
      ],
      'next' => [
        0,
        [
          ['文件.txt', 0, 4294967297, 2],
        ],
      ],
      'close' => null,
      _ => fail('未预期的方法'),
    };
    final entries = await source.directory('c:/').expand((e) => e).toList();
    expect(entries.first.folder, isTrue);
    expect(entries.last.bytes, 4294967297);
    expect(calls, [('directory', 'C:\\'), ('next', 12)]);
    calls.clear();
    await source.directory('C:\\').take(1).toList();
    expect(calls, [('directory', 'C:\\'), ('close', 12)]);
  });

  test('首个请求在途时取消，原生返回的非空游标仍然会释放', () async {
    final pending = Completer<Object?>();
    final requested = Completer<void>();
    answer = (call) async {
      if (call.method == 'close') return null;
      requested.complete();
      return pending.future;
    };
    final sub = source.directory('C:\\').listen((_) => fail('旧数据不应送达'));
    await requested.future;
    final done = sub.cancel();
    pending.complete([3, []]);
    await done;
    expect(calls.last, ('close', 3));
  });

  test('文件命令绑定绝对路径和 64 位创建时间；粘贴只能提交预览版本', () async {
    const path = r'D:\下载';
    const HostItem item = (path: r'D:\下载\使用说明.txt', created: 134429236550076431);
    final ref = [item.path, item.created];
    answer = (call) async => switch (call.method) {
      'directory' => [
        0,
        [
          ['使用说明.txt', 0, 36, 2, item.created],
        ],
      ],
      'editClipboard' => [
        101,
        true,
        [item.path],
      ],
      'editPaste' => ['使用说明 (2).txt'],
      _ => [],
    };
    expect((await source.directory(path).first).single.created, item.created);
    await source.create(path, '资料', directory: true);
    await source.create(path, '新的.txt', directory: false);
    await source.rename(item, '新名称.txt');
    await source.openFile(item);
    await source.copyFiles([item], cut: false);
    await source.copyFiles([item], cut: true);
    final preview = await source.inspectPaste();
    expect(preview.move, isTrue);
    expect(preview.paths, [item.path]);
    expect(await source.paste('C:\\', preview), ['使用说明 (2).txt']);
    await source.recycle([item]);
    expect(calls.map((c) => c.$1), [
      'directory',
      'editCreate',
      'editCreate',
      'editRename',
      'editOpen',
      'editCopy',
      'editCut',
      'editClipboard',
      'editPaste',
      'editRecycle',
    ]);
    expect(calls.map((c) => c.$2), [
      path,
      [path, '资料', true],
      [path, '新的.txt', false],
      [ref, '新名称.txt'],
      ref,
      [ref],
      [ref],
      null,
      ['C:\\', 101],
      [ref],
    ]);
  });

  test('进程通道每次提交都带创建时间，不接受缺失身份或仅 PID 的动作', () async {
    const key = (pid: 8104, start: 134429236550076431);
    const image = r'C:\Windows\notepad.exe';
    answer = (call) async => switch (call.method) {
      'taskInfo' => [image, 2],
      'taskBrowse' => [image],
      _ => [],
    };
    final info = await source.taskInfo(key);
    expect(info.path, image);
    expect(info.priority, TaskPriority.normal);
    await source.actOnTask(key, .switchTo);
    await source.actOnTask(key, .close);
    await source.actOnTask(key, .end);
    await source.setPriority(key, .low);
    await source.runTask((await source.browseTask())!);
    expect(calls.map((c) => c.$1), [
      'taskInfo',
      'taskSwitch',
      'taskClose',
      'taskEnd',
      'taskPriority',
      'taskBrowse',
      'taskRun',
    ]);
    for (final call in calls.take(4)) {
      expect(call.$2, [key.pid, key.start]);
    }
    expect(calls[4].$2, [key.pid, key.start, 0]);
    expect(calls.last.$2, image);
    calls.clear();
    await expectLater(source.actOnTask((pid: 8104, start: null), .end), throwsA(isA<MachineProblem>()));
    await expectLater(source.actOnTask((pid: 4, start: 1), .close), throwsA(isA<MachineProblem>()));
    for (final leaf in ['CON', 'AUX.txt', '..', '/', 'a:b', 'a\\b', 'nul ', 'COM¹.txt', 'x.']) {
      await expectLater(source.create('C:\\', leaf, directory: false), throwsA(isA<MachineProblem>()));
    }
    await expectLater(source.recycle([(path: 'C:\\', created: 1)]), throwsA(isA<MachineProblem>()));
    expect(calls, isEmpty);
  });

  test('操作失败不回显系统原文，区分替换、重名、剪贴板变化和受保护的任务', () async {
    for (final (code, status, hint) in [
      ('gone', 87, '进程已退出'),
      ('protected', 5, '非关键进程'),
      ('rename', 183, '同名'),
      ('item', 1006, '已不存在'),
      ('noRecycle', 0, '无法使用回收站'),
      ('clipboardChanged', 0, '剪贴板内容已改变'),
    ]) {
      answer = (_) async => throw PlatformException(code: code, details: status, message: 'private');
      await expectLater(
        source.inspectPaste(),
        throwsA(
          isA<MachineProblem>().having((e) => e.message, 'message', allOf(contains(hint), isNot(contains('private')))),
        ),
      );
    }
  });

  test('平台错误只暴露友好原因，不显示路径；故障页也回收游标', () async {
    answer = (call) async {
      if (call.method == 'directory') return [17, []];
      if (call.method == 'close') return null;
      throw PlatformException(code: 'directory', message: 'private-path', details: 5);
    };
    await expectLater(
      source.directory('C:\\').toList(),
      throwsA(isA<MachineProblem>().having((e) => e.message, '权限', '没有访问此文件夹的权限。')),
    );
    expect(calls.last, ('close', 17));
  });

  test('系统计数器保留 64 位时间、受限进程缺失值和物理磁盘速率', () async {
    answer = (_) async => [
      44000,
      81234567891,
      213456788,
      17179869184,
      1111111111,
      8,
      120.5,
      null,
      2,
      123,
      456,
      [
        [301, 132090104338497481, '编辑器.exe', true, 10, 721, 120000000, 50, 60, 77],
        [4, null, '系统', false, 100, null, null, null, null, null],
      ],
    ];
    final sample = await source.sample();
    expect(sample.processes.first.key, (pid: 301, start: 132090104338497481));
    expect(sample.processes.last.workingSet, isNull);
    expect(sample.processes.first.iconToken, 77);
    expect(sample.systemTicks, 81234567891);
    expect(sample.diskRead, 120.5);
    expect(sample.diskWrite, isNull);
    answer = (_) async => [
      Uint8List.fromList([137, 80]),
    ];
    expect(await source.windowIcon(77), [137, 80]);
    expect(calls.last, ('windowIcon', 77));
  });
}
