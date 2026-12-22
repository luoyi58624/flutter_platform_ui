// 文档选择与编辑器共用的内部内容、交互和附属层协议。

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../configuration/index.dart' show ElSelectionBehavior, ElSelectionHandle;
export '../configuration/index.dart' show ElSelectionBehavior, ElSelectionConfiguration, LongPressSelection;

import '../configuration/binding/handle.dart' as selection_handle;
import '../configuration/binding/magnifier.dart' as selection_magnifier;
import '../configuration/binding/toolbar.dart' as selection_toolbar;
import '../configuration/binding/transition.dart';
import '../../popup/geometry.dart' show ElPopupGeometry;
import '../../scroll/internal/viewport.dart' show ScrollViewport;
import '../../view/render/hit_bounds.dart' show OverflowHitBounds;
import '../../view/render/view.dart';
import '../../view/style/cascade/spec.dart';

import '../../view/style.dart';

import '../../view/index.dart';
import 'boundary.dart';
import 'chrome_host.dart';
export 'chrome_host.dart';
export 'auto_scroll.dart';
export 'boundary.dart';
part 'types.dart';
part 'participant.dart';
part 'actions.dart';
part 'overlay.dart';
part 'chrome.dart';
part 'interaction.dart';
part 'gestures.dart';
part 'island.dart';

/// 文档和编辑器读取同一份祖先样式，缺省时使用平台配色。
({Color background, Color? foreground}) resolveSelectionColors(BuildContext context) {
  final inherited = ElView.maybeOf(context)?.selectionStyle;
  final defaults = _platformSelectionColors(context);
  final background = inherited?.backgroundColor;
  return (
    background: background ?? defaults.background,
    foreground: inherited?.color ?? (background == null ? defaults.foreground : null),
  );
}

({Color background, Color? foreground}) _platformSelectionColors(BuildContext context) =>
    switch (defaultTargetPlatform) {
      TargetPlatform.windows ||
      TargetPlatform.macOS ||
      TargetPlatform.linux => (background: const Color(0xFF3367D1), foreground: const Color(0xFFFFFFFF)),
      TargetPlatform.iOS => (
        background: DefaultSelectionStyle.of(context).selectionColor ?? const Color(0x33007AFF),
        foreground: null,
      ),
      _ => (background: const Color(0x553B82F6), foreground: null),
    };
