/// 在应用入口用 [ComponentProvider] 安装 [CupertinoComponents] 的 iOS 风格组件。
library;

export 'package:core_widgets/base_widgets.dart'
    show
        BottomTabBarItem,
        ButtonGroupItem,
        ButtonThemeData,
        FormRule,
        InputState,
        NoticeController,
        PickerOption,
        RangeFormRule,
        RequiredFormRule,
        TabItem;
export 'package:core_widgets/cores.dart'
    show
        ComponentProvider,
        PopupPlacement,
        PopupState,
        PopupTrigger,
        TapEventDetails,
        ThemeModeData,
        ThemeModeProvider,
        ThemeType,
        Tokens;
export 'package:core_widgets/event.dart' show Event, EventHandler;
export 'package:core_widgets/style.dart' show SelectionMenuState, SelectionMenuType, SelectionStyle, Style;
export 'package:core_widgets/widgets.dart' show PageDriver;

export 'src/app/index.dart';
export 'src/components/index.dart';
export 'src/menus/index.dart';
export 'src/presentation/index.dart';
