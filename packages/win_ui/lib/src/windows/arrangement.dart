part of 'window.dart';

/// [WinWorkspace.arrange] 的排列方向。多窗口平铺会在空间不足时自动换行或换列。
enum WinWindowLayout {
  /// 从后到前错开标题栏。
  cascade,

  /// 优先分成若干横排。
  stacked,

  /// 优先分成若干纵列。
  sideBySide;

  Map<WinWindow, Rect>? _plan(WinWorkspace space, Size area) {
    if (!space.active || area.isEmpty || !area.isFinite) return null;
    final windows = space.frontToBack.where((w) => w.resizable && !w.minimized).toList();
    final n = windows.length;
    if (n == 0 || windows.any((w) => w.minimumSize.width > area.width || w.minimumSize.height > area.height)) {
      return null;
    }
    if (this == .cascade) {
      final step = windows.map((w) => w.titleBar.height).reduce(math.max).ceilToDouble();
      final count = math.min(n, 7);
      final dx = math.min(step * math.max(3, count - 1), (area.width * .24).floorToDouble());
      final dy = math.min(step * math.max(3, count - 1), (area.height * .24).floorToDouble());
      final rects = <WinWindow, Rect>{};
      for (final (i, w) in windows.reversed.indexed) {
        final sx = math.min(dx, area.width - w.minimumSize.width).floorToDouble();
        final sy = math.min(dy, area.height - w.minimumSize.height).floorToDouble();
        final fraction = count == 1 ? 0.0 : (i % count) / (count - 1);
        rects[w] =
            Offset((sx * fraction).roundToDouble(), (sy * fraction).roundToDouble()) &
            Size(area.width - sx, area.height - sy);
      }
      return rects;
    }
    if (n < 2) return null;
    final horizontal = this == .sideBySide;
    final main = horizontal ? area.width : area.height;
    final cross = horizontal ? area.height : area.width;
    double minMain(WinWindow w) => horizontal ? w.minimumSize.width : w.minimumSize.height;
    double minCross(WinWindow w) => horizontal ? w.minimumSize.height : w.minimumSize.width;
    final maxLanes = math.min(n, (main / windows.map(minMain).reduce(math.min)).floor());
    final preferred = math.max(3, math.sqrt(n).ceil());
    final choices = [for (var lanes = 2; lanes <= maxLanes; lanes++) lanes]
      ..sort((a, b) => (a - preferred).abs().compareTo((b - preferred).abs()));
    for (final count in choices) {
      final lanes = [for (var i = 0; i < count; i++) windows.sublist((i * n) ~/ count, ((i + 1) * n) ~/ count)];
      final lines = _edges(main, [for (final lane in lanes) lane.map(minMain).reduce(math.max)]);
      if (lines == null) continue;
      final result = <WinWindow, Rect>{};
      for (final (i, lane) in lanes.indexed) {
        final cells = _edges(cross, lane.map(minCross).toList());
        if (cells == null) break;
        for (final (j, w) in lane.indexed) {
          result[w] = horizontal
              ? Rect.fromLTRB(lines[i], cells[j], lines[i + 1], cells[j + 1])
              : Rect.fromLTRB(cells[j], lines[i], cells[j + 1], lines[i + 1]);
        }
      }
      if (result.length == n) return result;
    }
    return null;
  }

  /// 先照顾大于平均值的最小尺寸，其余等分。相邻窗口共用边界，不各自取整留下像素缝。
  static List<double>? _edges(double total, List<double> minimum) {
    final order = List.generate(minimum.length, (i) => i)..sort((a, b) => minimum[b].compareTo(minimum[a]));
    final sizes = List.filled(minimum.length, 0.0);
    var remaining = total.floorToDouble();
    final fraction = total - remaining;
    for (final (used, index) in order.indexed) {
      final left = minimum.length - used;
      final min = (minimum[index] - (index == sizes.length - 1 ? fraction : 0)).ceilToDouble();
      final size = math.max(min, (remaining / left).floorToDouble());
      if (size > remaining) return null;
      sizes[index] = size;
      remaining -= size;
    }
    final edges = [0.0];
    for (final size in sizes) {
      edges.add(edges.last + size);
    }
    edges.last = total;
    return edges;
  }
}
