import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:isolate';

/// 只访问本次 flutter_tester 自己的 VM Service，不改动测试框架全局的 HTTP 拦截。
class HeapProbe extends HttpOverrides {
  // VM 内部类名只辅助归因，不作为测试断言，升级 SDK 后可以调整。
  static const _collections = {
    '_HashSet',
    '_HashSetEntry',
    '_HashMap',
    '_HashMapEntry',
    '_Set',
    '_Map',
    '_List',
    '_Uint32List',
    'VarsBuildDependents',
    '_VarKeys',
    '_VarReader',
    '_VarIndex',
    'VarBucket',
  };

  /// 先请求 GC，再取同一份分配概况中的存活字节与实例数。不是进程 RSS 或累计分配量。
  Future<Map<String, Object>> collect() async {
    final server = (await Service.getInfo()).serverUri;
    if (server == null || InternetAddress.tryParse(server.host)?.isLoopback != true) {
      throw StateError('请使用 flutter test --enable-vmservice，在本机运行堆基准');
    }
    final uri = server
        .resolve('getAllocationProfile')
        .replace(queryParameters: {'isolateId': Service.getIsolateId(Isolate.current)!, 'gc': 'true'});
    final client = createHttpClient(null)..findProxy = (_) => 'DIRECT';
    try {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      final response = await request.close();
      final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map;
      final profile = data['result'] as Map?;
      if (profile == null) throw StateError('无法获取分配概况：${data['error']}');
      final objects = <String, int>{};
      var collectionBytes = 0;
      for (final member in profile['members'] as List) {
        final name = member['class']['name'] as String;
        final tracked = _collections.contains(name);
        if (tracked) collectionBytes += member['bytesCurrent'] as int;
        if (tracked || name == '_Reader' || name == 'StatelessElement') {
          objects[name] = (objects[name] ?? 0) + (member['instancesCurrent'] as int);
        }
      }
      return {
        'heapBytes': profile['memoryUsage']['heapUsage'] as int,
        'collectionBytes': collectionBytes,
        'objects': objects,
      };
    } finally {
      client.close(force: true);
    }
  }
}
