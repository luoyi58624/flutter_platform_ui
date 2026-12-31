import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PickerFieldState, PickerSession, TimePicker;
import 'package:flutter/gestures.dart' show computeHitSlop, kTouchSlop;
import 'package:flutter/services.dart' show KeyDownEvent;
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';
import '../picker_appearance.dart';

part 'clock.dart';
part 'm2.dart';
part 'm3.dart';

/// Material 时间字段。输入卡面与日期字段一致，双圈 24 小时表盘只编辑本次草稿。
class AndroidTimePicker extends TimePicker {
  AndroidTimePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.hourStep,
    super.minuteStep,
    super.secondStep,
    super.showSeconds,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.focusNode,
    super.placeholder,
    super.semanticLabel,
    super.style,
    this.themeData,
    this.error = false,
  });

  /// 与文本/日期字段共用描边或填充外观。
  final InputThemeData? themeData;

  /// 外部错误只改变描边，错误文本仍由 FormItem 展示。
  final bool error;

  @override
  Widget buildTrigger(BuildContext context, PickerFieldState<Duration> state) =>
      PickerAppearance.build(context, state, icon: Icons.access_time, style: style, themeData: themeData, error: error);

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<Duration> session) =>
      PickerAppearance.show(context, this, session);

  @override
  Widget buildPanel(BuildContext context, PickerSession<Duration> session) => _Clock(picker: this, session: session);
}
