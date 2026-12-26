import 'package:core_widgets/src/cores/selection/core/core.dart' show SelectionPaintOrderChildren;
import 'package:flutter/rendering.dart';

/// 经渲染诊断与选区遍历协议观察 Stack，不访问库私有的渲染类型或排序缓存。
extension StackDiagnostics on RenderBox {
  int _counter(String name) =>
      toDiagnosticsNode().getProperties().singleWhere((property) => property.name == name).value as int;

  int get debugLayerOrderRebuildCount => _counter('layerOrderRebuilds');
  int get debugLayerComparisons => _counter('layerComparisons');
  bool get debugUsesDefaultLayerOrder => _counter('zIndexInversions') == 0;
  int get debugOverflowHitProxyCount => _counter('overflowHitProxies');
  int get debugOverflowHitGeometryVersion => _counter('overflowHitGeometryVersion');

  List<RenderBox> get debugChildrenInPaintOrder {
    final result = <RenderBox>[];
    (this as SelectionPaintOrderChildren).visitSelectionChildrenInPaintOrder((child) => result.add(child as RenderBox));
    return result;
  }
}
