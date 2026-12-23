import 'dart:ui' show Canvas, Color, Image, PictureRecorder, Size;

import 'package:flutter/foundation.dart';

import '../../../official_widgets.dart' show BuildContext;

import 'package:vector_graphics/vector_graphics.dart' show BytesLoader, PictureInfo, vg;
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as compiler;

part 'cache.dart';

/// 由调用方提供矢量资源。渲染层仅在来源更换时解析，不关心资源来自哪里。
abstract interface class VectorIconSource {
  /// 无效来源返回 null；混色矢量可用当前图标色完成首次编译。
  Future<VectorIconResource>? resolve(Color color);
}

/// 单色和固定色只需要一份矢量字节。混色保留原文，只有主题色变化才重新编码。
final class VectorIconResource {
  /// 直接使用预编译的矢量字节。
  VectorIconResource(this.name, this._bytes, {required this.tint, this._mixedSource, this._initialColor});

  final String name;
  final bool tint;
  final Uint8List _bytes;
  final String? _mixedSource;
  final int? _initialColor;

  /// 纯 currentColor 在画布上着色，只有混色图标的绘制指令依赖颜色。
  int? pictureColor(Color color) => _mixedSource == null ? null : color.toARGB32();

  /// 编译 SVG。只有固定色与主题色混用时，才需要传入 currentColor 并保留源码。
  static Future<VectorIconResource> compile(
    String name,
    String source, {
    required bool tint,
    Color? currentColor,
  }) async {
    final argb = currentColor?.toARGB32();
    final bytes = await _encode(name, source, argb);
    return VectorIconResource(name, bytes, tint: tint, mixedSource: argb == null ? null : source, initialColor: argb);
  }

  static Future<Uint8List> _encode(String name, String source, int? argb) async {
    final input = (name, source, argb);
    return kDebugMode || kIsWeb ? _encodeSvg(input) : compute(_encodeSvg, input, debugLabel: 'ElIcon: $name');
  }

  static Uint8List _encodeSvg((String, String, int?) input) {
    final (name, source, argb) = input;
    return compiler.encodeSvg(
      xml: source,
      debugName: name,
      theme: argb == null ? const compiler.SvgTheme() : compiler.SvgTheme(currentColor: compiler.Color(argb)),
      enableClippingOptimizer: false,
      enableMaskingOptimizer: false,
      enableOverdrawOptimizer: false,
    );
  }

  Future<PictureInfo> _decode(int? color) async {
    final bytes = color == _initialColor ? _bytes : await _encode(name, _mixedSource!, color);
    final info = await vg.loadPicture(_CompiledIcon(name, bytes), null);
    if (info.size.isEmpty || !info.size.isFinite) {
      info.picture.dispose();
      throw FormatException('图标尺寸无效：$name');
    }
    return info;
  }
}

/// 交给 vector_graphics 解码，无需经由 Widget 加载资源。
final class _CompiledIcon extends BytesLoader {
  _CompiledIcon(this.name, Uint8List data) : bytes = ByteData.sublistView(data);

  final String name;
  final ByteData bytes;

  @override
  Future<ByteData> loadBytes(BuildContext? context) => SynchronousFuture(bytes);

  @override
  String toString() => 'ElIcon($name)';
}
