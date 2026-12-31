import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:collection/collection.dart' show MapEquality;
import 'package:flutter/foundation.dart';

import 'source_utils.dart';

typedef _Download = ({Uint8List bytes, bool cacheable});

/// 一次网络请求的不可变身份。请求头顺序不影响复用，调用方后续修改 Map 也不改变请求。
@immutable
final class ImageRequest {
  ImageRequest(this.url, {Map<String, String>? headers})
    : headers = headers == null || headers.isEmpty ? const {} : .unmodifiable(headers);

  final String url;
  final Map<String, String> headers;

  @override
  bool operator ==(Object other) => other is ImageRequest && url == other.url && mapEquals(headers, other.headers);

  @override
  int get hashCode =>
      headers.isEmpty ? url.hashCode : Object.hash(url, const MapEquality<String, String>().hash(headers));
}

/// 网络图片的磁盘缓存（dart:io 平台）：只保存未传请求头的图片，按修改时间判断是否过期。
///
/// 位图命中直接 native 读文件，字节不经过 Dart 堆；相同请求的并发读取共用一次下载；
/// 过期后重新下载，下载失败时回退到过期文件。位图缓存由官方 [ImageCache] 负责，这里只管字节。
class ImageDiskCache {
  ImageDiskCache._();

  /// 全局单例。
  static final ImageDiskCache instance = ImageDiskCache._();

  /// 磁盘缓存上限，超出后按修改时间清理最旧文件。
  static const int maxBytes = 200 << 20;

  /// 缓存有效期。
  static const Duration ttl = Duration(days: 7);

  static final HttpClient _client = HttpClient();

  Directory? _dirCache;
  int _writtenSinceTrim = 0;
  final _inFlight = <ImageRequest, Future<_Download>>{};

  Directory get _dir {
    return _dirCache ??= Directory('${Directory.systemTemp.path}${Platform.pathSeparator}el_image_cache')
      ..createSync(recursive: true);
  }

  /// 取回 [url] 的压缩字节缓冲。
  Future<ui.ImmutableBuffer> load(String url, {Map<String, String>? headers}) =>
      loadRequest(.new(url, headers: headers));

  /// 复用 Provider 已冻结的请求，保证实际下载与内存缓存使用相同身份。
  Future<ui.ImmutableBuffer> loadRequest(ImageRequest request) => _load(
    request,
    fromFile: (file) => ui.ImmutableBuffer.fromFilePath(file.path),
    fromBytes: ui.ImmutableBuffer.fromUint8List,
  );

  /// SVG 等需要 Dart 解码的资源只在成功解码后写入缓存，坏响应不覆盖可用的旧文件。
  Future<T> loadDecoded<T>(String url, Future<T> Function(Uint8List) decode, {Duration? timeout}) =>
      _load(.new(url), timeout: timeout, fromFile: (file) async => decode(await file.readAsBytes()), fromBytes: decode);

  Future<T> _load<T>(
    ImageRequest request, {
    Duration? timeout,
    required Future<T> Function(File) fromFile,
    required Future<T> Function(Uint8List) fromBytes,
  }) async {
    // 自定义请求头可能决定账号或图片版本，不能读写或回退到公共文件。
    if (request.headers.isNotEmpty) {
      final result = await (_inFlight[request] ?? _startDownload(request, timeout));
      return fromBytes(result.bytes);
    }
    // 旧版只按 URL 落盘，无法区分文件是否来自带请求头的请求。
    final file = File('${_dir.path}${Platform.pathSeparator}public-${fnv1aHex(request.url)}.bin');
    DateTime? modified;
    try {
      modified = await file.lastModified();
    } on FileSystemException {
      modified = null;
    }
    if (modified != null && DateTime.now().difference(modified) < ttl) {
      try {
        return await fromFile(file);
      } catch (_) {
        // 缓存损坏或文件被系统清理，转而重新下载。
        modified = null;
      }
    }
    try {
      final pending = _inFlight[request];
      final result = await (pending ?? _startDownload(request, timeout));
      final decoded = await fromBytes(result.bytes);
      if (pending == null && result.cacheable) unawaited(_write(file, result.bytes));
      return decoded;
    } catch (_) {
      if (modified != null) return fromFile(file);
      rethrow;
    }
  }

  Future<_Download> _startDownload(ImageRequest request, Duration? timeout) {
    final download = _download(request.url, request.headers);
    final pending = timeout == null ? download : download.timeout(timeout);
    late final Future<_Download> tracked;
    return _inFlight[request] = tracked = pending.whenComplete(() {
      if (identical(_inFlight[request], tracked)) _inFlight.remove(request);
    });
  }

  Future<_Download> _download(String url, Map<String, String> headers) async {
    final request = await _client.getUrl(Uri.parse(url));
    headers.forEach(request.headers.add);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
    }
    final bytes = await consolidateHttpClientResponseBytes(response);
    final control = response.headers.value(HttpHeaders.cacheControlHeader) ?? '';
    return (bytes: bytes, cacheable: !control.contains('no-store'));
  }

  /// 异步原子落盘（先写临时文件再 rename）；写失败只损失缓存，不影响图片显示。
  Future<void> _write(File file, Uint8List bytes) async {
    try {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes);
      await tmp.rename(file.path);
      _writtenSinceTrim += bytes.length;
      if (_writtenSinceTrim >= maxBytes ~/ 4) {
        _writtenSinceTrim = 0;
        await _trim();
      }
    } catch (_) {}
  }

  /// 超出 [maxBytes] 时按修改时间删除最旧文件。
  Future<void> _trim() async {
    final entries = <({File file, DateTime at, int size})>[];
    var total = 0;
    await for (final entity in _dir.list()) {
      if (entity is! File) continue;
      final stat = await entity.stat();
      entries.add((file: entity, at: stat.modified, size: stat.size));
      total += stat.size;
    }
    entries.sort((a, b) => a.at.compareTo(b.at));
    for (final e in entries) {
      if (total <= maxBytes) break;
      try {
        await e.file.delete();
        total -= e.size;
      } catch (_) {}
    }
  }

  /// 清空磁盘缓存。
  Future<void> clear() async {
    try {
      await for (final entity in _dir.list()) {
        if (entity is File) await entity.delete();
      }
    } catch (_) {}
  }

  /// 测试钩子：改用指定缓存目录。
  @visibleForTesting
  void debugReset({Directory? dir}) {
    _dirCache = dir;
    _writtenSinceTrim = 0;
    _inFlight.clear();
  }
}
