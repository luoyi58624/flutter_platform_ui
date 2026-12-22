import 'dart:math' as math;
import 'dart:ui' show Offset, Path, Rect;

/// 从视觉行字框构造连续圆角轮廓。抵消共用边后再描边，避免逐行圆角留下缺口；
/// 所有轮廓一次填色，半透明选区也不会在接缝处叠深。不做 Path.combine 或逐字符运算。
Path roundedSelectionPath(List<Rect> rects, double radius) {
  final rows = <(double, double), List<Rect>>{};
  for (final rect in rects) {
    if (rect.isEmpty) continue;
    (rows[(rect.top, rect.bottom)] ??= []).add(rect);
  }
  final edges = <Offset, List<Offset>>{};
  final horizontal = <double, List<(double, int)>>{};
  void edge(Offset from, Offset to) {
    if (from != to) (edges[from] ??= []).add(to);
  }

  void rectangle(Rect rect) {
    edge(rect.topRight, rect.bottomRight);
    edge(rect.bottomLeft, rect.topLeft);
    (horizontal[rect.top] ??= []).addAll([(rect.left, 1), (rect.right, -1)]);
    (horizontal[rect.bottom] ??= []).addAll([(rect.left, -1), (rect.right, 1)]);
  }

  // 同一视觉行的双向文字字框先合并相交区间，保留真正分离的选中片段。
  for (final row in rows.values) {
    row.sort((a, b) => a.left.compareTo(b.left));
    var merged = row.first;
    for (final next in row.skip(1)) {
      if (next.left <= merged.right) {
        merged = merged.expandToInclude(next);
      } else {
        rectangle(merged);
        merged = next;
      }
    }
    rectangle(merged);
  }
  for (final entry in horizontal.entries) {
    final events = entry.value..sort((a, b) => a.$1.compareTo(b.$1));
    var count = 0;
    var previous = events.first.$1;
    for (var i = 0; i < events.length;) {
      final x = events[i].$1;
      if (count > 0) edge(Offset(previous, entry.key), Offset(x, entry.key));
      if (count < 0) edge(Offset(x, entry.key), Offset(previous, entry.key));
      while (i < events.length && events[i].$1 == x) {
        count += events[i].$2;
        i++;
      }
      previous = x;
    }
  }
  int direction(Offset vector) => vector.dx > 0
      ? 0
      : vector.dy > 0
      ? 1
      : vector.dx < 0
      ? 2
      : 3;
  final path = Path();
  while (edges.isNotEmpty) {
    final first = edges.keys.first;
    final points = <Offset>[first];
    var current = first;
    Offset? previous;
    do {
      final outgoing = edges[current];
      if (outgoing == null) break;
      var index = 0;
      if (outgoing.length > 1 && previous != null) {
        final incoming = direction(current - previous);
        // 仅在角点接触的片段各自闭合，不把对角组件拼成自交轮廓。
        const priority = [1, 0, 3, 2];
        for (var i = 1; i < outgoing.length; i++) {
          final turn = (direction(outgoing[i] - current) - incoming) % 4;
          final chosen = (direction(outgoing[index] - current) - incoming) % 4;
          if (priority.indexOf(turn) < priority.indexOf(chosen)) index = i;
        }
      }
      final next = outgoing.removeAt(index);
      if (outgoing.isEmpty) edges.remove(current);
      previous = current;
      current = next;
      if (current != first) points.add(current);
    } while (current != first);
    if (points.length < 3) continue;
    // 去掉共线中间点，否则每个行边界都会无谓地压缩圆角半径。
    final corners = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final before = points[(i - 1) % points.length];
      final at = points[i];
      final after = points[(i + 1) % points.length];
      if ((at.dx - before.dx) * (after.dy - at.dy) != (at.dy - before.dy) * (after.dx - at.dx)) corners.add(at);
    }
    for (var i = 0; i < corners.length; i++) {
      final at = corners[i];
      final before = corners[(i - 1) % corners.length] - at;
      final after = corners[(i + 1) % corners.length] - at;
      final r = math.min(radius, math.min(before.distance, after.distance) / 2);
      final enter = at + before * (r / before.distance);
      final exit = at + after * (r / after.distance);
      if (i == 0) path.moveTo(enter.dx, enter.dy);
      path
        ..lineTo(enter.dx, enter.dy)
        ..quadraticBezierTo(at.dx, at.dy, exit.dx, exit.dy);
    }
    path.close();
  }
  return path;
}
