import 'package:flutter_test/flutter_test.dart';

import 'commit.dart' as commit;
import 'reader_cleanup.dart' as reader_cleanup;
import 'responsive_multiview.dart' as responsive_multiview;
import 'vars_dependency_collection.dart' as vars_dependency_collection;
import 'vars_index.dart' as vars_index;

void main() {
  group('commit', commit.main);
  group('reader_cleanup', reader_cleanup.main);
  group('responsive_multiview', responsive_multiview.main);
  group('vars_dependency_collection', vars_dependency_collection.main);
  group('vars_index', vars_index.main);
}
