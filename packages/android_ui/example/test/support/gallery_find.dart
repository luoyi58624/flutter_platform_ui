import 'package:core_widgets/cores.dart' show Text;
import 'package:flutter_test/flutter_test.dart';

/// 按画廊实际使用的核心文本节点定位，不匹配源码字符串或可编辑字段。
abstract final class GalleryFind {
  static Finder text(String value) =>
      find.byWidgetPredicate((w) => w is Text && w.data == value, description: '画廊文字 $value');
}
