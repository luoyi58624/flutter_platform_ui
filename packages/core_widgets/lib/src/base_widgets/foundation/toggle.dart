import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';

/// 布尔控件共用的绑定和交互；具体控件决定如何切换及提供读屏语义。
abstract class ToggleState<T extends ModelValue<bool>> extends State<T> with ModelValueMixin<T, bool> {
  @override
  bool get defaultValue => false;

  /// 点击、空格和读屏操作共用此入口。
  void toggle();

  late final _event = Event(
    config: const EventConfig(keyboardActivation: .space),
    onTap: (event) {
      if (!event.defaultPrevented) toggle();
    },
  );

  /// 子类可在同一个命中节点补充手势，不要再添加一层点击动作或键盘激活。
  @protected
  Event get toggleEvent => _event;

  /// 只用于内置标记；自绘控件保留自己的尺寸和反馈。
  static const defaultStyle = Style(
    minWidth: 32,
    minHeight: 32,
    widthFactor: 1,
    heightFactor: 1,
    alignment: .center,
    borderRadius: .all(.circular(6)),
    userSelect: .none,
    cursor: SystemMouseCursors.click,
    onHover: .new(bgColor: .new(0x102861dd)),
    onTap: .new(bgColor: .new(0x202861dd)),
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 2, outlineColor: .new(0xff2861dd))),
    onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
  );

  /// 在交互节点内构建外观，保证 Div.of 订阅的是控件自身状态。
  Div buildToggle({
    FocusNode? focusNode,
    required Style? style,
    required bool disabled,
    required Semantics semantics,
    required WidgetBuilder? builder,
    Widget? indicator,
    Object? label,
  }) {
    final mark = builder == null ? indicator : Builder(builder: builder);
    return Div(
      focusNode: focusNode,
      style: style ?? (indicator == null ? null : defaultStyle),
      selected: value,
      disabled: disabled,
      event: disabled ? null : toggleEvent,
      semantics: semantics,
      child: label == null
          ? mark
          : Row(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                ?mark,
                Flexible(child: Div(child: label)),
              ],
            ),
    );
  }
}
