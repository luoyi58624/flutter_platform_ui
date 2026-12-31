import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';

/// 布尔控件共用的绑定和交互；具体控件决定如何切换及提供读屏语义。
abstract class ToggleState<T extends ModelValue<D>, D> extends State<T> with ModelValueMixin<T, D> {
  /// 当前是否选中。分组选项的业务值不一定是布尔值。
  bool get checked;

  /// 合并平台样式与实例样式后的交互区，标记和反馈可以直接读取。
  Style get style => _style;
  late Style _style;

  /// 各控件从自己的 token 开始构建，实例样式在 [buildToggle] 统一合并。
  @protected
  Style buildDefaultStyle();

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

  /// 在现有交互节点上附加平台反馈，不额外注册点击或键盘操作。
  @protected
  Widget buildFeedback(Div item) => item;

  /// 在交互节点内构建外观，保证 Div.of 订阅的是控件自身状态。
  @protected
  Widget buildToggle({
    FocusNode? focusNode,
    Style? style,
    required bool disabled,
    required Semantics semantics,
    required WidgetBuilder builder,
    Widget Function(Div item)? itemBuilder,
  }) {
    _style = buildDefaultStyle().merge(style);
    final item = Div(
      focusNode: focusNode,
      style: _style,
      selected: checked,
      disabled: disabled,
      event: disabled ? null : toggleEvent,
      semantics: semantics,
      child: Builder(builder: builder),
    );
    return itemBuilder?.call(item) ?? buildFeedback(item);
  }
}
