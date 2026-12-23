import 'dart:math' as math;
import 'dart:ui' show Picture;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../official_widgets.dart' show Element, ElementVisitor, Widget;

import '../element/content_binding.dart';
import '../render/view.dart';
import '../style/style.dart';
import '../style/dependency_scope.dart';
import '../style/internal/bit_mask.dart';
import '../style/internal/content.dart';
import '../style/resolved/style.dart';
import 'resource.dart';

part 'binding.dart';

final class _IconParentData extends ContainerBoxParentData<RenderBox> {}

/// ElIcon 提交给 ElView 的内部载荷。普通字符串不参与图标识别。
@immutable
final class VectorIconData {
  const VectorIconData(
    this.source, {
    required this.pixelRatio,
    required this.scaler,
    required this.matchTextDirection,
    this.fallbackDirection,
    this.placeholder,
    this.error,
  });

  final VectorIconSource source;
  final double pixelRatio;
  final TextScaler scaler;
  final bool matchTextDirection;
  final TextDirection? fallbackDirection;
  final Widget? placeholder;
  final Widget? error;
}

/// ElView 的矢量图标内容模块。尺寸只依赖样式和约束，资源就绪通常只需要重绘。
final class IconEngine implements ViewContent {
  IconEngine(this._host, this._data) {
    _load();
  }

  final ElRenderView _host;
  VectorIconData _data;
  _IconBinding? _binding;
  VectorIconResource? _source;
  IconPicture? _picture;
  IconPicture? _pending;
  int _generation = 0;
  bool _failed = false;
  Size _size = Size.zero;
  Offset _offset = Offset.zero;
  Paint? _tint;

  @override
  VectorIconData get payload => _data;

  ElResolvedStyle get _style => _host.committedResolvedStyle;
  Color get _color => _style.inheritedBox.iconColor ?? ElInheritedBox.initial.iconColor!;
  Widget? get _fallback => _failed ? _data.error : (_picture == null ? _data.placeholder : null);
  bool get _mirror =>
      _data.matchTextDirection && (_style.inheritedBox.direction ?? _data.fallbackDirection) == TextDirection.rtl;

  @visibleForTesting
  Picture? get pictureForTest => _picture?.info?.picture;

  @visibleForTesting
  Color? get tintForTest => _picture?.tint == true ? _color : null;

  @visibleForTesting
  bool get mirroredForTest => _mirror;

  @override
  ContentElementBinding createElementBinding(ContentElementHost host) => _binding = _IconBinding(host, this);

  @override
  void setPayload(Object? value) {
    final next = value! as VectorIconData;
    final previous = _data;
    _data = next;
    if (previous.scaler != next.scaler) _host.markNeedsLayout();
    if (previous.source != next.source) {
      _release();
      _load();
      _host.markNeedsPaint();
    } else if (previous.pixelRatio != next.pixelRatio ||
        previous.matchTextDirection != next.matchTextDirection ||
        previous.fallbackDirection != next.fallbackDirection) {
      _host.markNeedsPaint();
    }
  }

  @override
  bool tryUpdatePayload(Object? value) => false;

  void _load() {
    final generation = _generation;
    final source = _data.source.resolve(_color);
    if (source == null) {
      _failed = true;
      return;
    }
    source.then(
      (svg) {
        if (generation != _generation) return;
        _source = svg;
        _resolvePicture();
      },
      onError: (Object error) {
        if (generation == _generation) _fail();
      },
    );
  }

  // 换色期间保留上一帧；切换名称时则立即清空，迟到的回调不再持有绘制权。
  void _resolvePicture() {
    final source = _source;
    if (source == null || _pending != null) return;
    final color = source.pictureColor(_color);
    if (_picture != null && _picture!.color == color) return;
    final entry = _pending = IconPicture.acquire(source, color);
    if (entry.info != null) {
      _ready(entry);
    } else {
      entry.ready.then((_) => _ready(entry));
    }
  }

  void _ready(IconPicture entry) {
    if (!identical(entry, _pending)) return;
    _pending = null;
    // 混色过渡最多等待一次编译，跳过等待期间已经过时的中间颜色。
    if (entry.color != _source!.pictureColor(_color)) {
      entry.release();
      _resolvePicture();
      return;
    }
    if (entry.info == null) {
      entry.release();
      _fail();
      return;
    }
    _picture?.release();
    _picture = entry;
    _failed = false;
    _binding?.syncFallback();
    _host.markNeedsPaint();
  }

  void _fail() {
    _failed = true;
    _picture?.release();
    _picture = null;
    _binding?.syncFallback();
    _host.markNeedsPaint();
  }

  void _release() {
    _generation++;
    _pending?.release();
    _pending = null;
    _picture?.release();
    _picture = null;
    _source = null;
    _tint = null;
    _failed = false;
  }

  double _extent(ElResolvedStyle style) =>
      _data.scaler.scale(style.inheritedBox.iconSize ?? ElInheritedBox.initial.iconSize!);

  @override
  Size layout(
    BoxConstraints constraints,
    Offset origin, {
    required ElResolvedStyle style,
    bool fillWidth = false,
    bool dry = false,
  }) {
    final size = constraints.loosen().constrain(Size.square(_extent(style)));
    if (!dry) {
      _size = size;
      _host.firstChild?.layout(BoxConstraints.tight(size));
    }
    return size;
  }

  @override
  void finishLayout(Size contentSize) {
    final alignment = _style.box.alignment?.resolve(_style.inheritedBox.direction ?? .ltr) ?? Alignment.center;
    _offset =
        _host.contentOrigin +
        alignment.alongOffset(Offset(contentSize.width - _size.width, contentSize.height - _size.height));
    final child = _host.firstChild;
    if (child != null) (child.parentData! as BoxParentData).offset = _offset;
  }

  @override
  double intrinsicWidth({required bool isMin}) => _extent(_style);

  @override
  double intrinsicHeight(double width, {required bool isMin}) => _extent(_style);

  @override
  double? actualBaseline(TextBaseline baseline) => null;

  @override
  double? dryBaseline(
    BoxConstraints constraints,
    Size contentSize,
    Offset origin,
    TextBaseline baseline, {
    bool fillWidth = false,
  }) => null;

  @override
  void paint(PaintingContext context, Offset offset) {
    final entry = _picture;
    final info = entry?.info;
    final origin = offset + _offset;
    if (entry == null || info == null) {
      final child = _host.firstChild;
      if (child != null) context.paintChild(child, origin);
      return;
    }
    if (_size.isEmpty) return;
    final scale = math.min(_size.width / info.size.width, _size.height / info.size.height);
    final target = Alignment.center.inscribe(info.size * scale, origin & _size);
    final canvas = context.canvas;
    final mirror = _mirror;
    if (entry.tint) {
      final paint = _tint ??= Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(_color, BlendMode.srcIn);
      final mask = entry.maskFor(target.size * _data.pixelRatio);
      if (mask != null) {
        // 直接对共享蒙版着色，避免每个图标每帧创建一个离屏图层。
        if (mirror) {
          canvas.save();
          canvas.translate(target.left + target.right, 0);
          canvas.scale(-1, 1);
        }
        canvas.drawImageRect(mask, Rect.fromLTWH(0, 0, mask.width.toDouble(), mask.height.toDouble()), target, paint);
        if (mirror) canvas.restore();
        return;
      }
      canvas.saveLayer(target, paint);
    } else {
      canvas.save();
    }
    canvas.translate(mirror ? target.right : target.left, target.top);
    canvas.scale(mirror ? -scale : scale, scale);
    canvas.drawPicture(info.picture);
    canvas.restore();
  }

  @override
  void styleCommit(ElResolvedStyle previous, ElResolvedStyle current, FieldMask changedMask) {
    if (previous.inheritedBox.iconColor != current.inheritedBox.iconColor) {
      _tint = null;
      _resolvePicture();
    }
    if (previous.inheritedBox.direction != current.inheritedBox.direction) _host.markNeedsLayout();
  }

  @override
  bool canPaintOpacity(ElInheritedText text) => false;

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! _IconParentData) child.parentData = _IconParentData();
  }

  @override
  bool hitTest(BoxHitTestResult result, Offset position) =>
      _host.defaultHitTestChildren(result, position: position) ||
      (_picture != null && (_offset & _size).contains(position));

  @override
  void visitHitBoundsChildren(void Function(RenderBox child, Offset offset) visitor) {
    final child = _host.firstChild;
    if (child != null) visitor(child, _offset);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_offset.dx, _offset.dy, 0, 1);

  @override
  MouseCursor get cursor => MouseCursor.defer;

  @override
  bool get needsCompositing => false;

  @override
  bool get clipsHitBounds => false;

  @override
  void beginHitTest() {}

  @override
  void describeSemantics(SemanticsConfiguration config) {}

  @override
  void declarationChanged(ElStyle? previous, ElStyle? current) {}

  @override
  void attach() {}

  // GlobalKey 换父时只会短暂离树，同一宿主继续持有资源，真正卸载时再归还。
  @override
  void detach() {}

  @override
  void dispose() {
    _binding = null;
    _release();
  }
}
