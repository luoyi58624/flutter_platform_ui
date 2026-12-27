import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:flutter/rendering.dart' show RenderConstrainedBox;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('内部宿主可独立使用 EventEngin', () {
    final render = RenderConstrainedBox(additionalConstraints: BoxConstraints.tight(Size(1, 1)));
    final dispatcher = EventEngin(render, null);
    addTearDown(dispatcher.dispose);
    expect(EventEngin.of(render), same(dispatcher));
  });
}
