/// 在 main 中通过 [Components.instance] 设置 [IosComponents] 的 iOS 风格组件。
library;

export 'package:core_widgets/base_widgets.dart'
    show
        App,
        Components,
        ThemeType,
        ComponentVariant,
        Tokens,
        white,
        black,
        transparent,
        Form,
        FormState,
        FormItem,
        FormLabelPosition,
        FormItemThemeData,
        Select,
        SelectOption,
        SelectState,
        Input,
        InputNumber,
        InputThemeData,
        InputNumberState,
        Button,
        ButtonThemeData,
        ButtonGroup,
        Option,
        IconButton,
        IconButtonThemeData,
        Slider,
        SliderThemeData,
        SliderMark,
        SliderValueLabelDisplay,
        Checkbox,
        CheckboxGroup,
        Radio,
        RadioGroup,
        RadioThemeData,
        Switch,
        SwitchThemeData,
        BottomTabBarItem,
        FormRule,
        InputState,
        NoticeController,
        PickerOption,
        RangeFormRule,
        RequiredFormRule,
        TabItem;
export 'package:core_widgets/cores.dart'
    show
        H1,
        H2,
        H3,
        H4,
        H5,
        H6,
        P,
        B,
        I,
        U,
        Del,
        Ins,
        Mark,
        Small,
        Sub,
        Sup,
        Code,
        Kbd,
        PopupPlacement,
        PopupState,
        PopupTrigger,
        TapEventDetails,
        ThemeModeData,
        ThemeModeProvider;
export 'package:core_widgets/event.dart' show Event, EventHandler;
export 'package:core_widgets/style.dart' show SelectionMenuState, SelectionMenuType, SelectionStyle, Style;
export 'package:core_widgets/widgets.dart' show PageDriver;

export 'src/app/index.dart';
export 'src/components/index.dart';
export 'src/menus/index.dart';
export 'src/presentation/index.dart';
