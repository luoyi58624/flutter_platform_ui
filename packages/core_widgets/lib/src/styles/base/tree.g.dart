// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tree.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$TreeStyle {
  TreeStyle copyWith({
    Object? height = $absent,
    Object? rowHeight = $absent,
    Object? indent = $absent,
    Object? labelReserve = $absent,
    Object? rowPadding = $absent,
    Object? tree = $absent,
    Object? row = $absent,
    Object? expand = $absent,
  }) {
    final $self = this as TreeStyle;
    return TreeStyle(
      height: identical(height, $absent) ? $self.height : (height as num?)?.toDouble(),
      rowHeight: identical(rowHeight, $absent) ? $self.rowHeight : (rowHeight! as num).toDouble(),
      indent: identical(indent, $absent) ? $self.indent : (indent! as num).toDouble(),
      labelReserve: identical(labelReserve, $absent) ? $self.labelReserve : (labelReserve! as num).toDouble(),
      rowPadding: identical(rowPadding, $absent) ? $self.rowPadding : rowPadding! as EdgeInsetsGeometry,
      tree: identical(tree, $absent) ? $self.tree : tree! as Style,
      row: identical(row, $absent) ? $self.row : row! as Style,
      expand: identical(expand, $absent) ? $self.expand : expand! as Style,
    );
  }
}
