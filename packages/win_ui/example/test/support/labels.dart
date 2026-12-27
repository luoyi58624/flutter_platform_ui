import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 同时定位示例直接渲染的内核文字和控件内的标签，沿用测试树的顺序和可见性。
class DeskLabels extends Finder {
  DeskLabels.text(this._value) : _partial = false, _inner = find.text(_value);
  DeskLabels.containing(this._value) : _partial = true, _inner = find.textContaining(_value);

  final String _value;
  final bool _partial;
  final Finder _inner;

  @override
  String get description => '桌面文字 “$_value”';

  @override
  Iterable<Element> findInCandidates(Iterable<Element> candidates) {
    // descendant 会针对局部树的每个节点调用 contains。只在本次查询内收集，
    // 避免惰性迭代器每判断一次都重新遍历整棵应用树，也不跨帧保留 Element。
    final visible = candidates.toList(growable: false);
    final native = _inner.findInCandidates(visible).toSet();
    final result = <Element>[];
    for (final element in visible) {
      if (element.widget case Text(:final data) when data is String) {
        if (_partial ? data.contains(_value) : data == _value) result.add(element);
      } else if (native.contains(element)) {
        result.add(element);
      }
    }
    return result;
  }

  /// 用实际排版节点的一行最大内在宽度检测截断，不依赖私有的段落渲染器。
  static void expectFits(WidgetTester tester, Finder finder) {
    final box = tester.renderObject<RenderBox>(finder);
    expect(box.getMaxIntrinsicWidth(box.size.height), lessThanOrEqualTo(box.size.width + .5));
  }
}
