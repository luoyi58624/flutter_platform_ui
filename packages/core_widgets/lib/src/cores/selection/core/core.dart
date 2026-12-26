// 文档选择与编辑器共用的内部内容、交互和附属层协议。

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style, UserSelect;
import '../../div/index.dart';
import '../../div/render/div.dart';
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

/// 文档和编辑器共享祖先的 [Style.onSelection]，未声明时使用半透明底色并保留原文字色。
({Color background, Color? foreground}) resolveSelectionColors(BuildContext context) {
  final inherited = Div.maybeOf(context)?.selectionStyle;
  return (background: inherited?.backgroundColor ?? const Color(0x553B82F6), foreground: inherited?.color);
}
