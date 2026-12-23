part of 'index.dart';

/// 一次排序同时得出稳定的升序与降序：等值行在两个方向上都保持输入顺序。
typedef _TableSortOrders = ({List<ElTableRow> ascending, List<ElTableRow> descending});

/// 按 [plan] 对 [rows] 排序；列声明了 sorter 就用它比较整行，否则比较单元格值。
_TableSortOrders _sortTableRows(List<ElTableRow> rows, _TableColumnPlan plan) {
  final sorter = plan.column.sorter;
  // 单元格值只读取一次，比较过程中不再反复取值。
  final values = sorter == null ? [for (final row in rows) plan.valueOf(row)] : const <Object?>[];
  int compare(int a, int b) => sorter == null ? _compareTableValues(values[a], values[b]) : sorter(rows[a], rows[b]);

  // 等值时按输入下标排，结果与排序算法是否稳定无关。
  final order = List<int>.generate(rows.length, (index) => index)
    ..sort((a, b) {
      final result = compare(a, b);
      return result != 0 ? result : a - b;
    });
  final ascending = [for (final index in order) rows[index]];

  // 降序只翻转值组的先后，组内仍是输入顺序。
  final descending = <ElTableRow>[];
  var end = order.length;
  while (end > 0) {
    var start = end - 1;
    while (start > 0 && compare(order[start - 1], order[end - 1]) == 0) {
      start--;
    }
    for (var cursor = start; cursor < end; cursor++) {
      descending.add(rows[order[cursor]]);
    }
    end = start;
  }
  return (ascending: List.unmodifiable(ascending), descending: List.unmodifiable(descending));
}

/// 单元格值的默认比较：null 排最后，数字按大小，同类型可比较值按自身顺序，其余按文本。
int _compareTableValues(Object? a, Object? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  if (a is num && b is num) return a.compareTo(b);
  if (a is Comparable && a.runtimeType == b.runtimeType) return a.compareTo(b);
  return a.toString().compareTo(b.toString());
}
