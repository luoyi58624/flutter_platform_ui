import 'dart:io';

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart' show EmptyWidget;

/// 一个进程只开一次开关，避免前面的场景提前挂载待测组件。
void main() {
  const count = 100;
  const blue = Color(0xff0066cc);
  final target = Platform.environment['MOUNT_TARGET'] ?? 'SizedBox';
  final row = switch (target) {
    'SizedBox' => const SizedBox(width: 48, height: 8),
    'DivSize' => const Div(style: Style(width: 48, height: 8)),
    'ColoredBox' => const SizedBox(width: 48, height: 8, child: ColoredBox(color: blue)),
    'DivColor' => const Div(style: Style(width: 48, height: 8, bgColor: blue)),
    'Text' => const Text('Ag', style: ResolvedStyle.initialTextStyle, textScaler: TextScaler.noScaling, maxLines: 1),
    'DivText' => const Div(child: 'Ag', style: Style(maxLines: 1)),
    _ => throw ArgumentError.value(target, 'MOUNT_TARGET'),
  };

  testWidgets('EmptyWidget -> $count x $target', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 2000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final show = ValueNotifier(false);
    addTearDown(show.dispose);
    final content = Column(children: List<Widget>.filled(count, row));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (_, visible, _) => visible ? content : EmptyWidget.instance,
        ),
      ),
    );
    expect(find.byWidget(EmptyWidget.instance), findsOneWidget);

    final watch = Stopwatch()..start();
    show.value = true;
    await tester.pump();
    watch.stop();

    expect(find.byWidget(EmptyWidget.instance), findsNothing);
    expect(find.byWidget(row), findsNWidgets(count));
    debugPrintSynchronously('EmptyWidget -> $count x $target: ${watch.elapsedMicroseconds} us');
  }, semanticsEnabled: false);
}
