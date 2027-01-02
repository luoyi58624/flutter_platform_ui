// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'table.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$TableEvent implements ElMergeModel<TableEvent> {
  TableEvent copyWith({
    Object? onSort = $absent,
    Object? onClearSort = $absent,
    Object? onSelectionChanged = $absent,
    Object? onCurrentChanged = $absent,
    Object? onExpansionChanged = $absent,
    Object? onRowTap = $absent,
    Object? onRowDoubleTap = $absent,
    Object? onRowSecondaryTap = $absent,
    Object? onCellTap = $absent,
    Object? onColumnOrderChanged = $absent,
    Object? onColumnWidthsChanged = $absent,
    Object? onRowHeightsChanged = $absent,
  }) {
    final $self = this as TableEvent;
    return TableEvent(
      onSort: identical(onSort, $absent)
          ? $self.onSort
          : onSort as void Function(({bool ascending, Object columnKey}))?,
      onClearSort: identical(onClearSort, $absent) ? $self.onClearSort : onClearSort as void Function()?,
      onSelectionChanged: identical(onSelectionChanged, $absent)
          ? $self.onSelectionChanged
          : onSelectionChanged as void Function(TableSelectionChange)?,
      onCurrentChanged: identical(onCurrentChanged, $absent)
          ? $self.onCurrentChanged
          : onCurrentChanged as void Function(Map<String, Object?>?)?,
      onExpansionChanged: identical(onExpansionChanged, $absent)
          ? $self.onExpansionChanged
          : onExpansionChanged as void Function(Map<String, Object?>, bool)?,
      onRowTap: identical(onRowTap, $absent) ? $self.onRowTap : onRowTap as void Function(TableRowContext)?,
      onRowDoubleTap: identical(onRowDoubleTap, $absent)
          ? $self.onRowDoubleTap
          : onRowDoubleTap as void Function(TableRowContext)?,
      onRowSecondaryTap: identical(onRowSecondaryTap, $absent)
          ? $self.onRowSecondaryTap
          : onRowSecondaryTap as void Function(TableRowContext, Offset)?,
      onCellTap: identical(onCellTap, $absent) ? $self.onCellTap : onCellTap as void Function(TableCell)?,
      onColumnOrderChanged: identical(onColumnOrderChanged, $absent)
          ? $self.onColumnOrderChanged
          : onColumnOrderChanged as void Function(List<Object>)?,
      onColumnWidthsChanged: identical(onColumnWidthsChanged, $absent)
          ? $self.onColumnWidthsChanged
          : onColumnWidthsChanged as void Function(Map<Object, double>)?,
      onRowHeightsChanged: identical(onRowHeightsChanged, $absent)
          ? $self.onRowHeightsChanged
          : onRowHeightsChanged as void Function(Map<Object, double>)?,
    );
  }

  @override
  TableEvent merge(TableEvent? other) {
    final $self = this as TableEvent;
    if (other == null) return $self;

    return TableEvent(
      onSort: other.onSort ?? $self.onSort,
      onClearSort: other.onClearSort ?? $self.onClearSort,
      onSelectionChanged: other.onSelectionChanged ?? $self.onSelectionChanged,
      onCurrentChanged: other.onCurrentChanged ?? $self.onCurrentChanged,
      onExpansionChanged: other.onExpansionChanged ?? $self.onExpansionChanged,
      onRowTap: other.onRowTap ?? $self.onRowTap,
      onRowDoubleTap: other.onRowDoubleTap ?? $self.onRowDoubleTap,
      onRowSecondaryTap: other.onRowSecondaryTap ?? $self.onRowSecondaryTap,
      onCellTap: other.onCellTap ?? $self.onCellTap,
      onColumnOrderChanged: other.onColumnOrderChanged ?? $self.onColumnOrderChanged,
      onColumnWidthsChanged: other.onColumnWidthsChanged ?? $self.onColumnWidthsChanged,
      onRowHeightsChanged: other.onRowHeightsChanged ?? $self.onRowHeightsChanged,
    );
  }
}
