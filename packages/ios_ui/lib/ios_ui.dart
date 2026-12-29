/// 在应用入口用 [ComponentProvider] 安装 [CupertinoComponents] 的 iOS 风格组件。
library;

export 'package:core_widgets/base_widgets.dart' show ButtonGroupItem, ButtonThemeData;
export 'package:core_widgets/cores.dart'
    show ComponentProvider, TapEventDetails, ThemeModeData, ThemeModeProvider, ThemeType, Tokens;
export 'package:core_widgets/event.dart' show Event, EventHandler;
export 'package:core_widgets/style.dart' show Style;

export 'src/activity_indicator.dart' show CupertinoActivityIndicator;
export 'src/button.dart' show CupertinoButton;
export 'src/components.dart' show CupertinoComponents, CupertinoVersion;
export 'src/segmented_control.dart' show CupertinoSegmentedControl;
export 'src/slider.dart' show CupertinoSlider;
export 'src/switch.dart' show CupertinoSwitch;
