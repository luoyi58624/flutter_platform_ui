import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TabBuilder, TabItemState, TabStyleBuilder, Tabs;

import '../../../commons/ripple.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 页签。宽屏等分、窄屏滚动与正文生命周期均由基础 Tabs 管理。
class AndroidTabs<T> extends Tabs<T> {
  const AndroidTabs({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required super.tabs,
    super.style,
    super.tabStyle,
    super.contentStyle,
    super.keepAlive,
    super.disabled,
    super.autofocus,
  }) : super(minTabWidth: 90, maxTabWidth: 264, minTabHeight: 48);

  @override
  TabStyleBuilder<T> get tabStyleBuilder => _style;

  @override
  TabBuilder<T> get tabBuilder =>
      (context, _, row) => row.withRipple(color: Div.of(context).primary, opacity: .12);
}
