import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TabBuilder, TabItemState, TabStyleBuilder, Tabs;

import '../../../commons/ripple/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 页签。宽屏等分、窄屏滚动与正文生命周期均由基础 Tabs 管理。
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
  TabStyleBuilder<T> get tabStyleBuilder =>
      (context, tab) => context.useM3 ? _m3Style(context, tab) : _style(context, tab);

  @override
  TabBuilder<T> get tabBuilder =>
      (context, tab, row) =>
          context.useM3 ? _m3Tab(context, tab, row) : row.withRipple(color: Div.of(context).primary, opacity: .12);
}
