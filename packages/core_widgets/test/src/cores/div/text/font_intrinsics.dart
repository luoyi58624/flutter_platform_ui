import 'dart:io';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

void main() {
  testWidgets('字体延迟加载后，固有宽度与实际文本宽度同步更新', (tester) async {
    const family = 'ElLateIntrinsicFont';
    const style = Style(fontFamily: family, fontSize: 24, widthFactor: 1);
    const measured = ValueKey('measured'), natural = ValueKey('natural');
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: TestFrame(
          child: Column(
            mainAxisSize: .min,
            children: [
              IntrinsicWidth(
                child: Div(key: measured, style: style, child: 'WWWW'),
              ),
              Div(key: natural, style: style, child: 'WWWW'),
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
