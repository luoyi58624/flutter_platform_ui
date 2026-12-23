import 'dart:io';

import 'package:base_ui/base_ui.dart' show ElStyle, ElView;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('字体延迟加载后，固有宽度与实际文本宽度同步更新', (tester) async {
    const family = 'ElLateIntrinsicFont';
    const style = ElStyle(fontFamily: family, fontSize: 24, widthFactor: 1);
    const measured = ValueKey('measured'), natural = ValueKey('natural');
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Column(
            mainAxisSize: .min,
            children: [
              IntrinsicWidth(
                child: ElView(key: measured, style: style, child: 'WWWW'),
              ),
              ElView(key: natural, style: style, child: 'WWWW'),
            ],
          ),
        ),
      ),
    );
    final before = tester.getSize(find.byKey(natural)).width;
    expect(tester.getSize(find.byKey(measured)).width, closeTo(before, .01));

    await tester.runAsync(() async {
      // 使用 Flutter 自带的字体，避免联网、系统字体依赖或新增二进制测试资源。
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final bytes = await File('${artifacts.path}/material_fonts/roboto-regular.ttf').readAsBytes();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });
    await tester.binding.handleSystemMessage({'type': 'fontsChange'});
    await tester.pump();
    final after = tester.getSize(find.byKey(natural)).width;
    expect(after, isNot(closeTo(before, .01)), reason: '确认实际加载了不同字宽的字体');
    expect(tester.getSize(find.byKey(measured)).width, closeTo(after, .01));
  }, timeout: const Timeout(Duration(seconds: 1)));
}
