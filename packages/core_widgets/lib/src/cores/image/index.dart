import 'dart:async';
import 'dart:typed_data';

import '../../../flutter_widgets.dart';
import '../../styles/style/style.dart' show Style;
import '../../events/event.dart';
import '../div/index.dart' show Div;
import '../stack/index.dart' show Stack, Positioned;
import 'provider_resolver_stub.dart' if (dart.library.io) 'provider_resolver_io.dart' as image_provider_resolver;
import 'render/image.dart';
import 'sized_image.dart';

/// 图片加载完成信息（[Image.onLoad] 入参）。
@immutable
class ImageLoadInfo {
  const ImageLoadInfo({required this.width, required this.height});

  /// 图片原始像素宽。
  final double width;

  /// 图片原始像素高。
  final double height;

  @override
  String toString() => 'ImageLoadInfo($width x $height)';
}

/// 核心图片标签，语义对应 HTML `img`，只负责加载、绘制、事件与选区能力。
///
/// 图片预览等组合行为由上层组件库封装，不属于本标签职责。
///
/// [src] 三协议自动识别（无需选构造）：
/// - `http://` / `https://` → 网络图；
/// - `asset://xxx` 或 `assets/` 前缀 → 包内资源；
/// - `file://` URI 或裸文件路径（含 Windows 盘符）→ 本地文件。
///
/// 内存字节用 [Image.memory]。
///
/// 占位与错误：[placeholder] 在加载完成前显示，[error] 在加载失败后显示；
/// 两者与 [onLoad] / [onError] 均未配置时组件走零开销直挂路径（不额外监听
/// 图片流，行为与配置前完全一致）。
class Image extends StatefulWidget {
  /// 创建图片组件；[src] 按上述规则自动识别来源。
  /// 网络图的 [headers] 参与缓存判等。非 Web 平台传入非空请求头时不使用公共磁盘缓存。
  Image(
    String this.src, {
    super.key,
    this.alt,
    this.width,
    this.height,
    double scale = 1.0,
    Map<String, String>? headers,
    this.color,
    this.colorBlendMode,
    this.fit,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.centerSlice,
    this.matchTextDirection = false,
    this.invertColors = false,
    this.isAntiAlias = false,
    this.filterQuality = FilterQuality.medium,
    this.style,
    this.event,
    this.disabled = false,
    this.placeholder,
    this.error,
    this.onLoad,
    this.onError,
  }) : image = image_provider_resolver.imageProviderForSource(src, scale: scale, headers: headers),
       scale = scale;

  /// 内存图片。
  Image.memory(
    Uint8List bytes, {
    super.key,
    this.src,
    this.alt,
    this.width,
    this.height,
    double scale = 1.0,
    this.color,
    this.colorBlendMode,
    this.fit,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.centerSlice,
    this.matchTextDirection = false,
    this.invertColors = false,
    this.isAntiAlias = false,
    this.filterQuality = FilterQuality.medium,
    this.style,
    this.event,
    this.disabled = false,
    this.placeholder,
    this.error,
    this.onLoad,
    this.onError,
  }) : image = MemoryImage(bytes, scale: scale),
       scale = scale;

  /// 预解即将进入视口的图片，写入官方 [ImageCache]；[size] 是逻辑布局尺寸，需与实际展示尺寸一致才能命中。
  static Future<void> preload(
    String src, {
    required Size size,
    required double devicePixelRatio,
    BoxFit fit = BoxFit.cover,
    Map<String, String>? headers,
  }) {
    final provider = SizedImage(
      image_provider_resolver.imageProviderForSource(src, headers: headers),
      boxWidth: SizedImage.bucketOf(size.width, devicePixelRatio),
      boxHeight: SizedImage.bucketOf(size.height, devicePixelRatio),
      fit: fit,
    );
    final completer = Completer<void>();
    final stream = provider.resolve(ImageConfiguration(devicePixelRatio: devicePixelRatio));
    late final ImageStreamListener listener;
    void done() {
      if (!completer.isCompleted) completer.complete();
      stream.removeListener(listener);
    }

    listener = ImageStreamListener((_, _) => done(), onError: (_, _) => done());
    stream.addListener(listener);
    return completer.future;
  }

  /// 清空图片的内存缓存与网络磁盘缓存。
  static Future<void> clearCache() {
    PaintingBinding.instance.imageCache.clear();
    return image_provider_resolver.clearDiskCache();
  }

  /// 图片源（[src] 解析产物 / memory provider）。
  final ImageProvider image;

  /// 图片 URL / 资源标识。
  final String? src;

  /// 替代文本。复制选区时优先使用。
  final String? alt;

  /// 显式宽度。
  final double? width;

  /// 显式高度。
  final double? height;

  /// 图片 scale。
  final double scale;

  /// 颜色混合。
  final Color? color;

  /// 颜色混合模式。
  final BlendMode? colorBlendMode;

  /// 图片填充方式。
  final BoxFit? fit;

  /// 对齐。
  final AlignmentGeometry alignment;

  /// 重复方式。
  final ImageRepeat repeat;

  /// 九宫格切片。
  final Rect? centerSlice;

  /// 是否按文本方向镜像。
  final bool matchTextDirection;

  /// 是否反色。
  final bool invertColors;

  /// 是否抗锯齿。
  final bool isAntiAlias;

  /// 过滤质量。
  final FilterQuality filterQuality;

  /// 用于 userSelect 继承判断。
  final Style? style;

  /// 图片自身的指针与点击事件；未配置时不创建事件分发器。
  final Event? event;

  /// 是否禁用图片交互，禁用时取消进行中的输入。
  final bool disabled;

  /// 加载完成前的占位内容。有显式 [width]/[height] 时占位随图片尺寸。
  final Widget? placeholder;

  /// 加载失败后的内容。有显式 [width]/[height] 时同样随图片尺寸。
  final Widget? error;

  /// 加载完成回调（首帧解码完成，带原始像素尺寸）。
  final void Function(ImageLoadInfo info)? onLoad;

  /// 加载失败回调。
  final void Function(Object error)? onError;

  @override
  State<Image> createState() => _ImageState();
}

enum _ImagePhase { loading, ready, error }

class _ImageState extends State<Image> {
  _ImagePhase _phase = _ImagePhase.loading;

  bool get _tracksReady => widget.placeholder != null || widget.onLoad != null;

  bool get _tracksError => widget.error != null || widget.onError != null;

  /// 占位/错误/回调任一配置时才需要相位驱动 rebuild。
  bool get _tracksPhase => _tracksReady || _tracksError;

  @override
  void didUpdateWidget(Image oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _phase = _ImagePhase.loading;
  }

  /// render 的相位通道（post-frame 派发，可安全 setState）。
  void _handlePhase(ImageLoadPhase phase, {int? width, int? height, Object? error}) {
    if (!mounted) return;
    switch (phase) {
      case ImageLoadPhase.ready:
        if (_phase != _ImagePhase.ready) {
          widget.onLoad?.call(ImageLoadInfo(width: (width ?? 0).toDouble(), height: (height ?? 0).toDouble()));
          setState(() => _phase = _ImagePhase.ready);
        }
      case ImageLoadPhase.error:
        if (_phase != _ImagePhase.error) {
          if (error != null) widget.onError?.call(error);
          setState(() => _phase = _ImagePhase.error);
        }
      case ImageLoadPhase.loading:
        if (_phase != _ImagePhase.loading) setState(() => _phase = _ImagePhase.loading);
    }
  }

  @override
  Widget build(BuildContext context) {
    final raw = _RawImageView(
      view: widget,
      onLoadPhase: _tracksPhase ? _handlePhase : null,
      reportReady: _tracksReady,
      reportError: _tracksError,
    );
    if (!_tracksPhase) return raw;
    // 恒挂 render（加载由它驱动），占位/错误作为覆盖层盖在其上；
    // 完成后覆盖层移除、图片已在底层就位（无重挂闪烁）。
    final Widget? overlay = switch (_phase) {
      _ImagePhase.loading => widget.placeholder,
      _ImagePhase.error => widget.error,
      _ImagePhase.ready => null,
    };
    if (overlay == null) return raw;
    return Div(
      style: Style(width: widget.width, height: widget.height),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          raw,
          Positioned.fill(child: overlay),
        ],
      ),
    );
  }
}

/// 裸图片 render 挂载层：承接 Image 的全部绘制参数。
class _RawImageView extends LeafRenderObjectWidget {
  const _RawImageView({required this.view, required this.reportReady, required this.reportError, this.onLoadPhase});

  final Image view;
  final ImageLoadPhaseCallback? onLoadPhase;
  final bool reportReady;
  final bool reportError;

  @override
  ElRenderImage createRenderObject(BuildContext context) {
    final render = ElRenderImage(
      imageProvider: view.image,
      imageConfiguration: createLocalImageConfiguration(context),
      onLoadPhase: onLoadPhase,
      reportReady: reportReady,
      reportError: reportError,
      src: view.src,
      alt: view.alt,
      style: view.style,
      event: view.event,
      disabled: view.disabled,
      node: view,
      width: view.width,
      height: view.height,
      scale: view.scale,
      color: view.color,
      colorBlendMode: view.colorBlendMode,
      fit: view.fit,
      alignment: view.alignment,
      repeat: view.repeat,
      centerSlice: view.centerSlice,
      matchTextDirection: view.matchTextDirection,
      textDirection: view.matchTextDirection || view.alignment is! Alignment ? Directionality.maybeOf(context) : null,
      invertColors: view.invertColors,
      isAntiAlias: view.isAntiAlias,
      filterQuality: view.filterQuality,
    );
    return render;
  }

  @override
  void updateRenderObject(BuildContext context, ElRenderImage renderObject) {
    renderObject
      ..imageProvider = view.image
      ..imageConfiguration = createLocalImageConfiguration(context)
      ..onLoadPhase = onLoadPhase
      ..reportReady = reportReady
      ..reportError = reportError
      ..src = view.src
      ..alt = view.alt
      ..style = view.style
      ..disabled = view.disabled
      ..event = view.event
      ..node = view
      ..width = view.width
      ..height = view.height
      ..scale = view.scale
      ..color = view.color
      ..colorBlendMode = view.colorBlendMode
      ..fit = view.fit
      ..alignment = view.alignment
      ..repeat = view.repeat
      ..centerSlice = view.centerSlice
      ..matchTextDirection = view.matchTextDirection
      ..textDirection = view.matchTextDirection || view.alignment is! Alignment ? Directionality.maybeOf(context) : null
      ..invertColors = view.invertColors
      ..isAntiAlias = view.isAntiAlias
      ..filterQuality = view.filterQuality;
  }

  @override
  void didUnmountRenderObject(ElRenderImage renderObject) {
    renderObject.image = null;
  }
}
