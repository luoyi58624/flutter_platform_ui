import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart'
    show
        ContainerBoxParentData,
        ContainerRenderObjectMixin,
        RenderBoxContainerDefaultsMixin,
        PipelineOwner,
        BoxHitTestResult,
        PaintingContext;

part 'controller.dart';
part 'frame.dart';
part 'render.dart';

/// 占满工作区，窗口以外的指针事件交给下方桌面。
class WinWindowManager extends StatelessWidget {
  const WinWindowManager({super.key, required this.controller});

  final WinWindowController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final windows = controller._order.toList(growable: false);
      final active = controller.active;
      // 只有完全覆盖工作区的不透明窗口才允许暂停下方窗口。
      final cutoff = windows.lastIndexWhere((w) => !w.minimized && w.maximized);
      return _WindowLayer(
        controller: controller,
        windows: windows,
        children: [
          for (final (i, window) in windows.indexed)
            _WindowFrame(
              key: ObjectKey(window),
              window: window,
              active: active == window,
              hidden: window.minimized || i < cutoff,
            ),
        ],
      );
    },
  );
}
