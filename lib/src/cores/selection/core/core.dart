// 文档选择与编辑器共用的内部内容、交互和附属层协议。

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../components/index.dart' show ElComponentProvider;
import '../../../official_widgets.dart';
import '../../div/index.dart';
import '../../div/render/view.dart';
import '../../div/style/cascade/spec.dart';
import 'boundary.dart';

export 'auto_scroll.dart';
export 'boundary.dart';
export 'chrome_host.dart';

part 'types.dart';
part 'participant.dart';
part 'actions.dart';
part 'gestures.dart';
part 'island.dart';

/// 文档和编辑器读取同一份祖先样式，缺省时使用预设配色。
({Color background, Color? foreground}) resolveSelectionColors(BuildContext context) {
  final inherited = ElView.maybeOf(context)?.selectionStyle;
  final defaults = ElComponentProvider.of(context).selectionStyleBuilder?.call(context);
  final background = inherited?.backgroundColor;
  return (
    background: background ?? defaults?.bgColor ?? const Color(0x553B82F6),
    foreground: inherited?.color ?? (background == null ? defaults?.color : null),
  );
}
