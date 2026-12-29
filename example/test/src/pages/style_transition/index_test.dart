import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

part 'element_dialog.dart';
part 'floating_panel.dart';
part 'messages.dart';

void main() {
  group('Element Dialog', _elementDialogTests);
  group('普通弹窗与 Overlay', _floatingPanelTests);
  group('消息对比', _messageTests);
}

/// 从首页进入实际示例，覆盖入口、路由与交互。
extension _StyleDemo on WidgetTester {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> openDemo() async {
    await pumpWidget(const MainApp());
    await pumpAndSettle();
    final entry = label('Style 过渡');
    await ScrollScope.reveal(element(entry));
    await tap(entry);
    await pumpAndSettle();
  }
}
