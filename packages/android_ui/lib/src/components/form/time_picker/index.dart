import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TimePickerState, PickerSession, TimePicker;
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
class AndroidTimePickerState extends TimePickerState {
  @override
  Widget build(BuildContext context) => PickerAppearance.build(context, this, icon: Icons.access_time);

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<Duration> session) =>
      PickerAppearance.show(context, this, session);

  @override
  Widget buildPanel(BuildContext context, PickerSession<Duration> session) => _Clock(picker: widget, session: session);
}
