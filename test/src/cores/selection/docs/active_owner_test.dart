import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';

import '../support/selection.dart';

const _textStyle = Style(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem');

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  pageRouteBuilder: <T>(settings, builder) =>
      PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
  home: child,
);

void main() {
  testWidgets('切到源码保留示例状态，源码选中后清除旧范围和工具条', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final messenger = tester.binding.defaultBinaryMessenger;
    // 让 Android 工具条收到空动作清单，按正常流程完成首次布局。
    messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => <String, String>{});
    final example = SelectionController();
    final source = SelectionController();
    final showSource = ValueNotifier(false);
    final changes = <String?>[];
    addTearDown(() async {
      await tester.pumpWidget(const Div());
      example.dispose();
      source.dispose();
      showSource.dispose();
      messenger.setMockMethodCallHandler(SystemChannels.processText, null);
      debugDefaultTargetPlatformOverride = null;
    });

    const exampleKey = ValueKey('example-document');
    const exampleTextKey = ValueKey('example-text');
    const sourceTextKey = ValueKey('source-text');
    final visibleExampleText = find.byKey(exampleTextKey);
    final exampleDocument = find.byKey(exampleKey, skipOffstage: false);
    final toolbar = find.byKey(probeToolbarKey);
    await tester.pumpWidget(
      _app(
        Div(
          style: Style(alignment: Alignment.center),
          child: Div(
            style: Style(width: 320, height: 180),
            child: withSelectionProbe(
              SelectionProbeControls(),
              ValueListenableBuilder<bool>(
                valueListenable: showSource,
                builder: (context, sourceVisible, child) => Stack(
                  fit: StackFit.expand,
                  children: [
                    Visibility(visible: !sourceVisible, maintainState: true, child: child!),
                    if (sourceVisible)
                      DocsSelection(
                        controller: source,
                        child: Div(key: sourceTextKey, style: _textStyle, child: 'return 42;'),
                      ),
                  ],
                ),
                child: DocsSelection(
                  key: exampleKey,
                  controller: example,
                  onSelectionChanged: changes.add,
                  child: const Div(
                    style: Style(alignment: Alignment.topLeft),
                    child: Div(key: exampleTextKey, style: _textStyle, child: 'example text'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final mountedExample = tester.state(exampleDocument);
    await tester.longPressAt(glyphCenter(tester, visibleExampleText, 2));
    await tester.pumpAndSettle();
    expect(example.text, 'example');
    expect(participantRange(tester, visibleExampleText), const TextRange(start: 0, end: 7));
    expect(toolbar, findsOneWidget);

    showSource.value = true;
    await tester.pumpAndSettle();
    expect(tester.state(exampleDocument), same(mountedExample));
    expect(example.text, 'example');
    expect(source.hasSelection, isFalse);
    expect(changes, ['example']);

    final sourceWord = glyphCenter(tester, find.byKey(sourceTextKey), 2);
    final canceledPress = await tester.startGesture(sourceWord);
    await tester.pump(const Duration(milliseconds: 100));
    expect(example.text, 'example');
    expect(source.hasSelection, isFalse);
    await canceledPress.cancel();
    await tester.pump();
    expect(changes, ['example']);

    await tester.longPressAt(sourceWord);
    await tester.pumpAndSettle();
    expect(source.text, 'return');
    expect(example.text, isNull);
    expect(example.hasSelection, isFalse);
    expect(changes, ['example', null]);

    showSource.value = false;
    await tester.pumpAndSettle();
    expect(tester.state(exampleDocument), same(mountedExample));
    expect(participantRange(tester, visibleExampleText), isNull);
    expect(toolbar, findsNothing);
    await tester.longPressAt(glyphCenter(tester, visibleExampleText, 2));
    await tester.pumpAndSettle();
    expect(example.text, 'example');
    expect(toolbar, findsOneWidget);
  });
}
