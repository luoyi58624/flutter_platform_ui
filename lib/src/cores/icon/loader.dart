import 'dart:convert';
import 'dart:ui' show Color;

import 'package:el_annotation/el_annotation.dart' show $ElIconify;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, AssetManifest, rootBundle;

import '../image/provider_resolver_stub.dart'
    if (dart.library.io) '../image/provider_resolver_io.dart'
    as network;
import '../div/icon/resource.dart' show IconPicture, VectorIconResource, VectorIconSource;

typedef _IconBundle = ({Uri? baseUrl, Map<String, dynamic> icons});

/// 内联源码、自定义加载器与默认 Iconify 服务共用编译、请求合并和内存缓存。
@immutable
final class IconLoader implements VectorIconSource {
  const IconLoader.iconify(this.value, {this.loader}) : isSvg = false;
  const IconLoader.svg(this.value) : isSvg = true, loader = null;

  final String value;
  final bool isSvg;
  final Future<String> Function(String name)? loader;

  // 同一来源的挂载、更新和并发请求复用资源，不混用不同后端的同名图标。
  @override
  bool operator ==(Object other) =>
      other is IconLoader && value == other.value && isSvg == other.isSvg && loader == other.loader;

  @override
  int get hashCode => Object.hash(value, isSvg, loader);

  static final _pending = <IconLoader, Future<VectorIconResource>>{};
  static final _cache = <IconLoader, VectorIconResource>{};
  static Future<_IconBundle>? _bundle;
  static const _IconBundle _empty = (baseUrl: null, icons: {});
  // 宿主的资源转换器使用 el_ui 自带的模板，产物保留相同的包资源路径。
  static const _asset = 'packages/el_flutter/assets/el_icons.json';
  static const _capacity = 128;
  static const _timeout = Duration(seconds: 10);
  static Future<Uint8List> Function(Uri)? _testFetch;
  static int _generation = 0;
  static AssetBundle? _testAssets;

  /// 名称无效时同步返回 null。只缓存原图，样式、尺寸不同的实例共用同一次请求。
  @override
  Future<VectorIconResource>? resolve(Color color) {
    final source = _cache.remove(this);
    if (source != null) {
      _cache[this] = source;
      return SynchronousFuture(source);
    }
    if (!isSvg && !$ElIconify.isValidName(value)) return null;
    final generation = _generation;
    return _pending[this] ??= _resolve(color, generation).whenComplete(() {
      if (generation == _generation) _pending.remove(this);
    });
  }

  /// Debug 也读取应用配置，但不触发静态打包。已声明的私有配置读取失败时不能回退到公网。
  static Future<_IconBundle> _readBundle(AssetBundle assets) async {
    final manifest = await AssetManifest.loadFromAssetBundle(assets);
    if (manifest.getAssetVariants(_asset) == null) return _empty;
    final json = jsonDecode(await assets.loadString(_asset, cache: false)) as Map<String, dynamic>;
    return (baseUrl: $ElIconify.baseUrl(json), icons: json);
  }

  Future<VectorIconResource> _resolve(Color color, int generation) async {
    final name = value;
    final custom = loader;
    final VectorIconResource svg;
    if (isSvg) {
      svg = await _compile('inline', name, color);
    } else if (custom != null) {
      svg = await _compile(name, await custom(name).timeout(_timeout), color);
    } else {
      final fetch = _testFetch;
      final bundle = await (_bundle ??= _readBundle(_testAssets ?? rootBundle));
      svg = switch (bundle.icons[name]) {
        {'vec': final String data, 'tint': final bool tint} => VectorIconResource(name, base64Decode(data), tint: tint),
        {'svg': final String source} => await _compile(name, source, color),
        _ => await _download(name, $ElIconify.uri(name, baseUrl: bundle.baseUrl)!, color, fetch),
      };
    }
    if (generation != _generation) return svg;
    if (_cache.length >= _capacity) _cache.remove(_cache.keys.first);
    _cache[this] = svg;
    return svg;
  }

  static Future<VectorIconResource> _compile(String name, String source, Color color) {
    final svg = $ElIconify.parseSource(source);
    return VectorIconResource.compile(name, svg.source, tint: svg.tint, currentColor: svg.mixed ? color : null);
  }

  static Future<VectorIconResource> _download(
    String name,
    Uri uri,
    Color color,
    Future<Uint8List> Function(Uri)? fetch,
  ) async {
    Future<VectorIconResource> decode(Uint8List bytes) {
      // 校验并编译成功后才允许磁盘缓存接收原文。
      return _compile(name, utf8.decode(bytes), color);
    }

    return fetch == null ? network.decodeNetworkImage(uri, decode, timeout: _timeout) : decode(await fetch(uri));
  }

  /// 测试使用内存响应，不依赖网络和本机磁盘缓存。
  @visibleForTesting
  static void debugReset({Future<Uint8List> Function(Uri)? fetch, AssetBundle? assets, int capacity = _capacity}) {
    _generation++;
    IconPicture.clearCache(capacity: capacity);
    _cache.clear();
    _pending.clear();
    _testAssets = assets;
    _bundle = assets == null && fetch != null ? SynchronousFuture(_empty) : null;
    _testFetch = fetch;
  }
}
