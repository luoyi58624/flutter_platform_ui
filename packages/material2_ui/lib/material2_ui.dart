/// 基于 core_widgets 的 Material 2 外观组件。
library;

// 仅公开 M2 组件签名需要的模型和状态，基础控件由本库内部组合。
export 'package:core_widgets/base_widgets.dart'
    show
        BottomTabBarItem,
        ButtonGroupItem,
        ButtonGroupSelection,
        CheckboxGroupScope,
        CheckboxGroupState,
        DatePickerState,
        DialogActionCallback,
        DialogActionsState,
        DrawerScrollMode,
        InputNumberState,
        InputState,
        MenuBarState,
        NoticeController,
        PickerOption,
        PickerResolution,
        PickerSession,
        PickerState,
        RadioGroupScope,
        SelectOption,
        SelectState,
        SelectTriggerBuilder,
        SliderMark,
        SliderState,
        SliderValueLabelDisplay,
        TabItem,
        TableCell,
        TableCellBuilder,
        TableCellFormatter,
        TableCellStyleBuilder,
        TableColumn,
        TableColumnFixed,
        TableColumnType,
        TableController,
        TableEmptyBuilder,
        TableHeaderBuilder,
        TableHeaderCell,
        TableHeaderCellBuilder,
        TableHeaderCellScope,
        TableRow,
        TableRowContext,
        TableRowPredicate,
        TableRowStyleBuilder,
        TableSelectionState,
        TableSort,
        TableSummaryCell,
        TableSummaryCellBuilder,
        TableTagOption,
        TagState,
        TimePickerResolution,
        TimePickerState,
        TreeController,
        TreeItem,
        FormRule,
        RangeFormRule,
        RequiredFormRule,
        FormLabelPosition,
        PopupMenuItemsBuilder;
export 'package:core_widgets/cores.dart'
    show
        ComponentProvider,
        Components,
        ComponentVariant,
        ThemeType,
        LevelType,
        Tokens,
        TokenExt,
        ThemeModeProvider,
        ThemeModeData,
        Div,
        DivContextExt,
        Scroll,
        ScrollDriver,
        ScrollState,
        ScrollDimensions,
        ScrollMotion,
        VirtualPaintOrder,
        ScrollPhysics,
        ClampScrollPhysics,
        BounceScrollPhysics,
        OverscrollBuilder,
        ScrollScope,
        TwoAxisScroll,
        VirtualList,
        VirtualListController,
        VirtualGrid,
        VirtualMasonry,
        VirtualPadding,
        Icon,
        DragEventDetails,
        ProgressValue,
        ProgressShape,
        PlatformIcons,
        MenuItem,
        Popup,
        PopupState,
        PopupPlacement,
        PopupTrigger,
        PopupTransition,
        HoverIntent,
        TapEventDetails,
        StopPropagation;
export 'package:core_widgets/style.dart'
    show Style, TableStyle, TreeStyle, SliderStyle, CaretStyle, MenuStyle, MenuCheckIndicator;
export 'package:core_widgets/event.dart'
    show Event, EventHandler, EventConfig, KeyboardActivation, TableEvent, TableSelectionChange, TreeEvent;
export 'package:core_widgets/foundation.dart' show Shortcut;
export 'package:material_ui/material_ui.dart' show Icons;

export 'src/commons/color.dart' show M2Color, M2Colors;
export 'src/commons/ripple.dart' show M2RippleExt, M2RippleController;
export 'src/commons/shadow.dart' show M2Shadow;
export 'src/app/components.dart' show M2Components, M2SelectionStyle, M2Scrollbar;
export 'src/app/root.dart' show Material2Root;
export 'src/selection/menus.dart' show MaterialSelectionMenus;
export 'src/components/basic/divider.dart' show M2Divider;
export 'src/components/layout/scaffold.dart' show M2Scaffold;
export 'src/components/groups.dart' show M2CheckboxGroup, M2RadioGroup, M2TagGroup, M2ListGroup;
export 'src/components/form/form.dart' show M2Form, M2FormState;
export 'src/components/overlays/context_menu.dart' show M2ContextMenu;
export 'src/components/overlays/menu_style.dart' show MaterialMenuStyle;
export 'src/components/overlays/transitions.dart' show MaterialMenuTransitions;
export 'src/components/basic/button.dart' show M2Button, M2ButtonThemeData;
export 'src/components/basic/button_group.dart' show M2ButtonGroup;
export 'src/components/basic/card.dart' show M2Card;
export 'src/components/basic/icon.dart' show M2PlatformIcons;
export 'src/components/basic/icon_button.dart' show M2IconButton;
export 'src/components/data/list_tile.dart' show M2ListTile;
export 'src/components/data/menu_item.dart' show M2MenuItem, M2MenuItemThemeData;
export 'src/components/data/menu.dart' show M2Menu, M2MenuThemeData;
export 'src/components/data/progress.dart' show M2Progress;
export 'src/components/data/tag.dart' show M2Tag, M2TagThemeData;
export 'src/components/data/table.dart' show M2Table, M2TableThemeData;
export 'src/components/data/tree.dart' show M2Tree, M2TreeThemeData;
export 'src/components/form/radio.dart' show M2Radio;
export 'src/components/form/checkbox.dart' show M2Checkbox;
export 'src/components/form/switch.dart' show M2Switch, M2SwitchThemeData;
export 'src/components/form/slider.dart' show M2Slider, M2SliderThemeData;
export 'src/components/form/form_item.dart' show M2FormItem, M2FormItemThemeData;
export 'src/components/form/input.dart' show M2Input;
export 'src/components/form/input_number.dart' show M2InputNumber;
export 'src/components/form/select.dart' show M2Select;
export 'src/components/form/date_picker.dart' show M2DatePicker;
export 'src/components/form/time_picker.dart' show M2TimePicker;
export 'src/components/form/input_appearance.dart' show M2InputThemeData;
export 'src/components/feedback/tooltip.dart' show M2Tooltip, M2TooltipThemeData;
export 'src/components/feedback/drawer.dart' show M2Drawer, M2DrawerThemeData;
export 'src/components/feedback/dialog.dart' show M2Dialog, M2DialogThemeData;
export 'src/components/feedback/dialog_confirm.dart' show M2DialogConfirm;
export 'src/components/feedback/message.dart' show M2Message, M2MessageThemeData;
export 'src/components/feedback/toast.dart' show M2Toast, M2ToastThemeData;
export 'src/components/feedback/popup_menu.dart' show M2PopupMenu;
export 'src/components/feedback/dropdown.dart' show M2Dropdown;
export 'src/components/mobile/floating_toolbar.dart' show M2FloatingToolbar;
export 'src/components/mobile/picker.dart' show M2Picker, M2PickerThemeData;
export 'src/components/desktop/group_box.dart' show M2GroupBox, M2GroupBoxThemeData;
export 'src/components/desktop/menu_bar.dart' show M2MenuBar, M2MenuBarThemeData;
export 'src/components/navigation/tabs.dart' show M2Tabs;
export 'src/components/layout/app_bar.dart' show M2AppBar, M2AppBarThemeData;
export 'src/components/layout/bottom_tab_bar.dart' show M2BottomTabBar;
export 'src/theme.dart' show M2Theme;
export 'src/widgets/more_button.dart' show M2MoreButton;
