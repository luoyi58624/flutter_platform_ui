import 'package:flutter_test/flutter_test.dart';

import 'bold_text.dart' as bold_text;
import 'font_intrinsics.dart' as font_intrinsics;
import 'font_weight_adjustment.dart' as font_weight_adjustment;
import 'hit_test_stale_layout.dart' as hit_test_stale_layout;
import 'icon_layout.dart' as icon_layout;
import 'options.dart' as options;
import 'painter.dart' as painter;
import 'text_resolver.dart' as text_resolver;
import 'update_work.dart' as update_work;

void main() {
  group('bold_text', bold_text.main);
  group('font_intrinsics', font_intrinsics.main);
  group('font_weight_adjustment', font_weight_adjustment.main);
  group('hit_test_stale_layout', hit_test_stale_layout.main);
  group('icon_layout', icon_layout.main);
  group('options', options.main);
  group('painter', painter.main);
  group('text_resolver', text_resolver.main);
  group('update_work', update_work.main);
}
