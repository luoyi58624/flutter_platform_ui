part of 'resource.dart';

/// 共享一次解码和绘制指令。LRU 持有缓存所有权，每个正在等待或绘制的宿主另持一份引用。
final class IconPicture {
  IconPicture._(this._key) {
    ready = _decode();
  }

  static final _entries = <(VectorIconResource, int?), IconPicture>{};
  static int _capacity = 128;
  static const _maxMaskEdge = 128;
  static const _maxMaskSizes = 3;

  final (VectorIconResource, int?) _key;
  int _references = 0;
  bool _cached = true;
  PictureInfo? _info;
  Map<(int, int), Image?>? _masks;

  /// 首次解码完成后通知所有等待的宿主；失败时 [info] 为空，下一次挂载可重试。
  late final Future<void> ready;
  PictureInfo? get info => _info;
  int? get color => _key.$2;
  bool get tint => _key.$1.tint;

  /// 同一份资源不区分尺寸；单色图标改变颜色也不重新解码。
  static IconPicture acquire(VectorIconResource source, int? color) {
    final key = (source, color);
    final entry = _entries.remove(key) ?? IconPicture._(key);
    entry._references++;
    _entries[key] = entry;
    if (_entries.length > _capacity) _entries.remove(_entries.keys.first)!._evict();
    return entry;
  }

  Future<void> _decode() async {
    try {
      _info = await _key.$1._decode(color);
      // 慢请求返回时，最后一个宿主与缓存可能都已经放弃了这张图。
      _disposeIfUnused();
    } catch (error) {
      if (identical(_entries[_key], this)) _entries.remove(_key);
      _evict();
      debugPrint('ElIcon 解码 ${_key.$1.name} 失败：$error');
    }
  }

  /// 单色图标按物理尺寸复用透明度蒙版，颜色和镜像留到绘制时处理。
  /// 首次仅记录尺寸，避免为只画一次的图标或尺寸动画的中间帧分配纹理。
  Image? maskFor(Size pixels) {
    final info = _info;
    if (!tint || info == null || !pixels.isFinite || pixels.longestSide > _maxMaskEdge) return null;
    final width = pixels.width.round();
    final height = pixels.height.round();
    if (width < 1 || height < 1) return null;
    final key = (width, height);
    final masks = _masks ??= {};
    if (!masks.containsKey(key)) {
      if (masks.length == _maxMaskSizes) masks.remove(masks.keys.first)?.dispose();
      masks[key] = null;
      return null;
    }
    // 最常见的是同一尺寸反复重绘，无需每帧修改缓存顺序。
    if (masks.length > 1) masks[key] = masks.remove(key);
    return masks[key] ??= _rasterize(info, width, height);
  }

  static Image _rasterize(PictureInfo info, int width, int height) {
    // toImageSync 的宽高是截取范围，先将矢量指令缩放到对应的物理像素。
    final recorder = PictureRecorder();
    Canvas(recorder)
      ..scale(width / info.size.width, height / info.size.height)
      ..drawPicture(info.picture);
    final scaled = recorder.endRecording();
    try {
      return scaled.toImageSync(width, height);
    } finally {
      scaled.dispose();
    }
  }

  /// 更换图标、取消等待和卸载时由持有者归还。
  void release() {
    assert(_references > 0);
    _references--;
    _disposeIfUnused();
  }

  void _evict() {
    _cached = false;
    _disposeIfUnused();
  }

  void _disposeIfUnused() {
    if (_cached || _references != 0) return;
    for (final image in _masks?.values ?? const <Image?>[]) {
      image?.dispose();
    }
    _masks = null;
    _info?.picture.dispose();
    _info = null;
  }

  /// 清理绘制缓存所有权，不影响仍在显示的图标。
  static void clearCache({int capacity = 128}) {
    for (final entry in _entries.values) {
      entry._evict();
    }
    _entries.clear();
    _capacity = capacity;
  }
}
