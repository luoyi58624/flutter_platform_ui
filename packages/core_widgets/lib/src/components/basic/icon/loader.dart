import 'dart:convert';

import 'package:el_annotation/el_annotation.dart' show $ElIconify;
import 'package:flutter/foundation.dart' show SynchronousFuture, immutable;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;

import 'package:core_widgets/flutter_widgets.dart' show Color;

import '../../../cores/div/icon/resource.dart' show VectorIconResource, VectorIconSource;
import '../../../cores/image/provider_resolver_stub.dart'
    if (dart.library.io) '../../../cores/image/provider_resolver_io.dart'
    as network;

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
  static final _bundle = _readBundle();
  static const _IconBundle _empty = (baseUrl: null, icons: {});
  // 宿主的资源转换器使用 el_ui 自带的模板，产物保留相同的包资源路径。
  static const _asset = 'packages/el_flutter/assets/el_icons.json';
  static const _capacity = 128;
  static const _timeout = Duration(seconds: 10);

  /// 名称无效时同步返回 null。只缓存原图，样式、尺寸不同的实例共用同一次请求。
  @override
  Future<VectorIconResource>? resolve(Color color) {
    final source = _cache.remove(this);
    if (source != null) {
      _cache[this] = source;
      return SynchronousFuture(source);
    }
    if (!isSvg && !$ElIconify.isValidName(value)) return null;
    return _pending[this] ??= _resolve(color).whenComplete(() {
      _pending.remove(this);
    });
  }

  /// Debug 也读取应用配置，但不触发静态打包。已声明的私有配置读取失败时不能回退到公网。
  static Future<_IconBundle> _readBundle() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    if (manifest.getAssetVariants(_asset) == null) return _empty;
    final json = jsonDecode(await rootBundle.loadString(_asset, cache: false)) as Map<String, dynamic>;
    return (baseUrl: $ElIconify.baseUrl(json), icons: json);
  }

  /// 内联和自定义来源不访问应用资源或默认服务；只有成功编译的图标才写入缓存。
  Future<VectorIconResource> _resolve(Color color) async {
    final name = value;
    final custom = loader;
    final VectorIconResource svg;
    if (isSvg) {
      svg = await _compile('inline', name, color);
    } else if (custom != null) {
      svg = await _compile(name, await custom(name).timeout(_timeout), color);
    } else {
      final bundle = await _bundle;
      svg = switch (bundle.icons[name]) {
        {'vec': final String data, 'tint': final bool tint} => VectorIconResource(name, base64Decode(data), tint: tint),
        {'svg': final String source} => await _compile(name, source, color),
        _ => await _download(name, $ElIconify.uri(name, baseUrl: bundle.baseUrl)!, color),
      };
    }
    if (_cache.length >= _capacity) _cache.remove(_cache.keys.first);
    _cache[this] = svg;
    return svg;
  }

  static Future<VectorIconResource> _compile(String name, String source, Color color) {
    final svg = $ElIconify.parseSource(source);
    return VectorIconResource.compile(name, svg.source, tint: svg.tint, currentColor: svg.mixed ? color : null);
  }

  /// 校验并编译成功后才允许磁盘缓存接收原文。
  static Future<VectorIconResource> _download(String name, Uri uri, Color color) {
    return network.decodeNetworkImage(uri, (bytes) => _compile(name, utf8.decode(bytes), color), timeout: _timeout);
  }
}
