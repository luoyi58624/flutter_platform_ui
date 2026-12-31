import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 独立 Dart 进程：不要让解析整个 VM 堆概况的 Map/List 混入被测 Flutter 堆。
/// 只接收本次测试通过 stdin 给出的回环地址，不记录服务地址。
Future<void> main() async {
  try {
    await _Observer.serve().timeout(const Duration(seconds: 5));
  } catch (error) {
    // 不将可能包含服务地址的异常消息传回测试日志。
    stderr.writeln('VM 采样失败：${error.runtimeType}');
    await stderr.flush();
    exit(1);
  }
  // 这个独立 CLI 只服务一次测试；不要让 VM Service 的长连接拖延测试退出。
  exit(0);
}

/// 依次对同一 isolate 取请求 GC 后、挂载后 GC 前、再次请求 GC 后的类直方图。
class _Observer {
  _Observer(this.socket, this.id) : events = StreamIterator(socket);

  /// 先握手，随后仅响应父进程的 begin / end / stop。
  static Future<void> serve() async {
    final input = StreamIterator(stdin.transform(utf8.decoder).transform(const LineSplitter()));
    if (!await input.moveNext()) return;
    final args = jsonDecode(input.current) as Map;
    final uri = Uri.parse(args['uri'] as String);
    if (uri.scheme != 'http' || InternetAddress.tryParse(uri.host)?.isLoopback != true) {
      throw StateError('只支持本机 VM Service');
    }
    // 大型类直方图在回环地址传输，不让两端为压缩和解压反复占用 CPU。
    final socket = await WebSocket.connect(
      uri.resolve('ws').replace(scheme: 'ws').toString(),
      compression: .compressionOff,
    );
    final vm = _Observer(socket, args['id'] as String);
    try {
      await vm.listen();
      stdout.writeln('ready');
      while (await input.moveNext()) {
        if (input.current == 'begin') {
          await vm.begin();
          stdout.writeln('ready');
        } else if (input.current == 'end') {
          stdout.writeln(jsonEncode(await vm.end()));
        } else {
          break;
        }
      }
    } finally {
      await stdout.flush();
      unawaited(socket.close());
      await input.cancel();
    }
  }

  final WebSocket socket;
  final String id;
  final StreamIterator<dynamic> events;
  int _seq = 0;
  int _collections = 0, _beforeGC = 0;
  late Map<String, (int, int)> _before;

  Future<void> listen() => _call('streamListen', {'streamId': 'GC'});

  Future<Map> _call(String method, Map<String, Object> params) async {
    socket.add(jsonEncode({'jsonrpc': '2.0', 'id': ++_seq, 'method': method, 'params': params}));
    while (await events.moveNext()) {
      final data = jsonDecode(events.current as String) as Map;
      if (data['method'] == 'streamNotify') {
        final event = data['params']['event'];
        if (event['kind'] == 'GC' && event['isolate']?['id'] == id) _collections++;
        continue;
      }
      if (data['id'] != _seq || data['result'] == null) throw StateError('VM Service: $method 失败');
      return data['result'] as Map;
    }
    throw StateError('VM Service 已断开');
  }

  /// 用同一类名合并不同类型参数的实例；字节为对象本身大小，不含引用子图。
  Future<Map<String, (int, int)>> _profile({required bool gc}) async {
    final raw = await _call('getAllocationProfile', {'isolateId': id, if (gc) 'gc': true});
    final rows = <String, (int, int)>{};
    for (final member in raw['members'] as List) {
      final name = member['class']['name'] as String;
      final old = rows[name] ?? (0, 0);
      rows[name] = (old.$1 + (member['instancesCurrent'] as int), old.$2 + (member['bytesCurrent'] as int));
    }
    if (rows.isEmpty) throw StateError('VM 未返回类直方图');
    return rows;
  }

  Future<void> begin() async {
    _collections = 0;
    _before = await _profile(gc: true);
    _beforeGC = _collections;
    _collections = 0;
  }

  /// GC 前的增量只能作为分配近似值。若中途 GC，丢弃整组而非报告偏小的数。
  Future<Map<String, Object>> end() async {
    final mounted = await _profile(gc: false);
    final interrupted = _collections;
    final live = await _profile(gc: true);
    final total = List.filled(4, 0);
    final classes = <String, List<int>>{};
    for (final key in {..._before.keys, ...mounted.keys, ...live.keys}) {
      final (count, bytes) = _before[key] ?? (0, 0);
      final (n, b) = mounted[key] ?? (0, 0);
      final (l, s) = live[key] ?? (0, 0);
      final delta = [n - count, b - bytes, l - count, s - bytes];
      for (var i = 0; i < 4; i++) {
        total[i] += delta[i];
      }
      // 小样本也要能从各类原始行精确加总回来，包括数量不变、字节不同的可变长对象。
      if (delta.any((v) => v != 0)) classes[key] = delta;
    }
    return {
      'beforeGC': _beforeGC,
      'gc': interrupted,
      'afterGC': _collections - interrupted,
      'total': total,
      'classes': classes,
    };
  }
}
