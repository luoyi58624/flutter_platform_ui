import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/dispatcher.dart' show EventDispatcher;
import 'package:flutter/rendering.dart' show RenderConstrainedBox;
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

void main() {
  test('内部宿主可独立使用 EventDispatcher', () {
    final render = RenderConstrainedBox(additionalConstraints: BoxConstraints.tight(Size(1, 1)));
    final dispatcher = EventDispatcher(render);
    addTearDown(dispatcher.dispose);
    expect(EventDispatcher.of(render), same(dispatcher));
  });
}
