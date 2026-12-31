import 'package:flutter_test/flutter_test.dart';

import 'opacity.dart' as opacity;
import 'outline.dart' as outline;
import 'physical_pixels.dart' as physical_pixels;
import 'pixel_snap.dart' as pixel_snap;
import 'transform_direction.dart' as transform_direction;

void main() {
  group('opacity', opacity.main);
  group('outline', outline.main);
  group('physical_pixels', physical_pixels.main);
  group('pixel_snap', pixel_snap.main);
  group('transform_direction', transform_direction.main);
}
