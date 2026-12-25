import 'package:core_widgets/core_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

/// 事件组件测试共享的固定命中盒样式。

Style get eventTestDefaultStyle => const Style(width: 100, height: 100, bgColor: Color(0xFF00FF00));

/// 把 [view] 挂到最小可命中布局，供真实 Div wiring 合同复用。
Future<void> pumpEventView(WidgetTester tester, Div view) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(alignment: Alignment.topLeft, child: view),
    ),
  );
}

/// 在 [position] 以指定 [buttons] 完成一次鼠标按键点击。
Future<void> clickPointerButtonAt(WidgetTester tester, Offset position, int buttons, {int pointer = 1}) async {
  final gesture = await tester.createGesture(pointer: pointer, kind: PointerDeviceKind.mouse, buttons: buttons);
  await gesture.down(position);
  await gesture.up();
}
