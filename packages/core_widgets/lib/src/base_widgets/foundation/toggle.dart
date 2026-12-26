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

  /// 在交互节点内构建外观，保证 Div.of 订阅的是控件自身状态。
  Div buildToggle({
    FocusNode? focusNode,
    required Style? style,
    required bool disabled,
    required Semantics semantics,
    required WidgetBuilder? builder,
  }) => Div(
    focusNode: focusNode,
    style: style,
    selected: value,
    disabled: disabled,
    event: disabled ? null : _event,
    semantics: semantics,
    child: builder == null ? null : Builder(builder: builder),
  );
}
