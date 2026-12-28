import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart' show Image;
import 'package:core_widgets/src/cores/image/disk_cache_io.dart';
import 'package:core_widgets/src/cores/image/source_utils.dart';
import 'package:flutter/widgets.dart' hide Image;
import 'package:flutter_test/flutter_test.dart';

/// 本用例只访问进程内的回环服务器，不走 Widget 测试默认的模拟客户端。
class _LoopbackHttp extends HttpOverrides {}

void main() {
  test('内存身份包含请求头快照和缩放，忽略 Map 顺序和空请求头', () {
    const url = 'https://example.invalid/avatar';
    final headers = {'x-user': 'a', 'x-type': 'photo'};
    final original = Image(url, headers: headers).image;
    final same = Image(url, headers: {'x-type': 'photo', 'x-user': 'a'}).image;
    final hash = original.hashCode;
    headers['x-user'] = 'b';
    expect(original, same);
    expect(original.hashCode, hash);
    expect(same.hashCode, hash);
    expect(original, isNot(Image(url, headers: headers).image));
    expect(original, isNot(Image(url).image));
    expect(Image(url).image, Image(url, headers: {}).image);
    expect(Image(url).image, isNot(Image(url, scale: 2).image));
  });

  test('同 URL 的不同请求头不共用下载、旧文件或公共磁盘缓存', () async {
    final dir = Directory.systemTemp.createTempSync('image-config-');
    final cache = ImageDiskCache.instance..debugReset(dir: dir);
    addTearDown(() {
      cache.debugReset();
      dir.deleteSync(recursive: true);
    });
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final url = 'http://127.0.0.1:${server.port}/image';
    final requests = <String>[];
    server.listen((request) async {
      final user = request.headers.value('x-user') ?? 'public';
      requests.add(user);
      if (user == 'public') request.response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      request.response.write(user);
      await request.response.close();
    });
    final legacy = File.fromUri(dir.uri.resolve('${fnv1aHex(url)}.bin'))..writeAsStringSync('old');
    Future<int> load([String? user]) async {
      final bytes = await cache.load(url, headers: user == null ? null : {'x-user': user});
      final size = bytes.length;
      bytes.dispose();
      return size;
    }

    await HttpOverrides.runWithHttpOverrides(() async {
      expect(await Future.wait([load('a'), load('bb'), load('a'), load()]), [1, 2, 1, 6]);
      expect(requests, unorderedEquals(['a', 'bb', 'public']));
      expect(dir.listSync().single.path, legacy.path);
      File.fromUri(dir.uri.resolve('public-${fnv1aHex(url)}.bin')).writeAsStringSync('cached-public');
      expect(await load(), 13);
      expect(await load('bb'), 2);
      expect(requests, hasLength(4));
    }, _LoopbackHttp());
  });

  testWidgets('挂载图片不修改宿主的全局缓存配额', (tester) async {
    final cache = PaintingBinding.instance.imageCache;
    final limit = cache.maximumSizeBytes;
    addTearDown(() => cache.maximumSizeBytes = limit);
    cache.maximumSizeBytes = 1024;
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4AWMAAQAABQABDQottAAAAABJRU5ErkJggg==',
    );
    await tester.pumpWidget(Directionality(textDirection: .ltr, child: Image.memory(png)));
    expect(cache.maximumSizeBytes, 1024);
  });
}
