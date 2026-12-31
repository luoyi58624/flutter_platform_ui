import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/gestures.dart' show kTouchSlop;

import '../../app/index.dart' show Components, Tokens;
import '../../foundation/toggle/toggle.dart';
import '../form/index.dart' show FormModelValueMixin;

part 'state.dart';

/// [Tokens.switchControl]：开关各部位可独立配置选中和禁用样式。
@immutable
class const SwitchThemeData({
  /// 交互区。
  final Style? style,

  /// 轨道。
  final Style? trackStyle,

  /// 滑块。
  final Style? thumbStyle,
}) implements ElMergeModel<SwitchThemeData> {
  @override
  SwitchThemeData merge(SwitchThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          trackStyle: trackStyle?.merge(other.trackStyle) ?? other.trackStyle,
          thumbStyle: thumbStyle?.merge(other.thumbStyle) ?? other.thumbStyle,
        );
}

/// 在开关内部绘制外观，选中状态通过 Div.of(context).isSelected 读取。
typedef SwitchBuilder = Widget Function(BuildContext context, bool loading);

/// 带简易轨道和滑块的开关，支持表单绑定和异步确认。
class const Switch({
  super.key,
  super.value,
  super.modelValue,

  /// 禁止交互和聚焦。异步等待不等于禁用，等待时保留焦点。
  final bool disabled = false,

  /// 与开关共用点击、键盘和读屏操作的标签。
  final Object? label,

  /// 仅供读屏使用的名称。
  final String? semanticLabel,

  /// 按字段覆盖当前开关的主题。
  final SwitchThemeData? themeData,

  /// 可选的外部焦点节点。
  final FocusNode? focusNode,

  /// 交互区域的样式，支持 [Style.onSelected] 等状态变体。
  final Style? style,

  /// 替换默认轨道和滑块。
  final SwitchBuilder? builder,

  /// 在指示器外围排版标题、说明等非交互内容，整块共用开关的焦点、点击和读屏动作。
  /// 提供时仅指示器接收水平拖动；不要把第二个按钮或手势放进标签。
  final Widget Function(Widget indicator)? labelBuilder,

  /// 装饰已配置交互和语义的开关，例如让波纹跟随滑块。
  /// 异步等待时语义 enabled 为 false，装饰器应跳过新的按压反馈。
  final Widget Function(Div item)? itemBuilder,

  /// 为有滑块的外观启用水平拖动。extent 由实际拖动区域尺寸求两端的中心间距。
  /// 仅在横向拖动开始时测量一次；返回 0 表示当前宽度没有可拖动空间。
  /// preview 只在水平手势获胜后接收逻辑位置（关为 0、开为 1），结束或取消传 null。
  /// 松手越过中点才走一次正常切换；不提供时不注册拖动事件。
  final ({double Function(Size size) extent, ValueChanged<double?> preview})? drag,

  /// 用户请求切换时接收目标值；返回 Future 时先加载，成功后才提交值。
  ///
  /// 同步返回时立即提交；抛出异常或 Future 失败时保留原值并报告错误。
  /// 外部模型改值仍会触发此回调，但不会延迟或回滚外部写入。
  final FutureOr<void> Function(bool)? _onChanged,
}) extends ModelValue<bool> {
  @override
  FutureOr<void> Function(bool)? get onChanged => _onChanged;

  @override
  // ignore: no_logic_in_create_state
  SwitchState createState() => Components.instance.createSwitchState();
}
