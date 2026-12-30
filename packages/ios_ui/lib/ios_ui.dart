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

export 'src/accessories.dart' show CupertinoBadge, CupertinoDivider;
export 'src/action_sheet.dart' show CupertinoActionSheet, CupertinoActionSheetAction;
export 'src/activity_indicator.dart' show CupertinoActivityIndicator;
export 'src/alert_dialog.dart' show CupertinoAlertDialog, CupertinoDialogAction;
export 'src/app.dart' show CupertinoApp, CupertinoScrollBehavior;
export 'src/button.dart' show CupertinoButton;
export 'src/calendar.dart' show CupertinoCalendar;
export 'src/choice.dart'
    show CupertinoCheckbox, CupertinoCheckboxGroup, CupertinoChoice, CupertinoRadio, CupertinoRadioGroup;
export 'src/color_picker.dart' show CupertinoColorPicker, CupertinoColorPickerMode, CupertinoColorPickerLabels;
export 'src/components.dart' show CupertinoComponents, CupertinoVersion;
export 'src/content.dart' show CupertinoLabel, CupertinoLabelStyle, CupertinoContentUnavailableView;
export 'src/context_menu.dart' show CupertinoContextMenu, CupertinoContextMenuAction;
export 'src/expansion_tile.dart' show CupertinoExpansionTile, CupertinoExpansionTileController;
export 'src/form.dart'
    show CupertinoForm, CupertinoFormRow, CupertinoFormSection, CupertinoFormState, CupertinoTextFormFieldRow;
export 'src/list_section.dart' show CupertinoListSection, CupertinoListTile, CupertinoListTileChevron;
export 'src/menu.dart' show CupertinoMenuAnchor, CupertinoMenuButton, CupertinoMenuItem;
export 'src/navigation_bar.dart' show CupertinoNavigationBar, CupertinoNavigationBarBackButton;
export 'src/notice.dart' show CupertinoBanner, CupertinoToast;
export 'src/page_control.dart' show CupertinoPageControl, CupertinoPageControlBackgroundStyle, CupertinoPageView;
export 'src/page_route.dart'
    show CupertinoFullscreenDialogTransition, CupertinoPage, CupertinoPageRoute, CupertinoPageTransition;
export 'src/page_scaffold.dart' show CupertinoPageScaffold;
export 'src/picker.dart'
    show
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        CupertinoMultiPicker,
        CupertinoPicker,
        CupertinoPickerDefaultSelectionOverlay,
        CupertinoTimePicker,
        CupertinoTimePickerLabels,
        CupertinoTimerPicker,
        CupertinoTimerPickerMode;
export 'src/picker_field.dart'
    show CupertinoColorWell, CupertinoDatePickerField, CupertinoPickerField, CupertinoTimePickerField;
export 'src/popover.dart' show CupertinoPopover, CupertinoPopupSurface, CupertinoTooltip;
export 'src/popup_route.dart' show CupertinoDialogRoute, CupertinoModalPopupRoute;
export 'src/progress.dart' show CupertinoProgressView;
export 'src/scroll_view.dart' show CupertinoScrollView, CupertinoSliverNavigationBar, CupertinoSliverScrollView;
export 'src/scrollbar.dart' show CupertinoScrollbar;
export 'src/segmented_control.dart' show CupertinoSegmentedControl;
export 'src/sheet.dart' show CupertinoSheet, CupertinoSheetDetent, CupertinoSheetRoute;
export 'src/slider.dart' show CupertinoRangeSlider, CupertinoSlider;
export 'src/sliver_refresh.dart' show CupertinoSliverRefreshControl;
export 'src/split_view.dart' show CupertinoNavigationSplitView, CupertinoSidebar, CupertinoSidebarItem;
export 'src/stepper.dart' show CupertinoStepper;
export 'src/swipe_actions.dart'
    show CupertinoSwipeActions, CupertinoSwipeAction, CupertinoSwipeActionsController, CupertinoSwipeSide;
export 'src/switch.dart' show CupertinoSwitch;
export 'src/tab_bar.dart' show CupertinoTabBar;
export 'src/tab_scaffold.dart' show CupertinoTabController, CupertinoTabScaffold, CupertinoTabView;
export 'src/tabs.dart' show CupertinoTabs;
export 'src/text_field.dart' show CupertinoSearchTextField, CupertinoTextField;
export 'src/text_selection.dart'
    show CupertinoSelectionStyle, CupertinoSelectionActionsBuilder, CupertinoTextSelectionToolbar, CupertinoMagnifier;
export 'src/theme.dart'
    show CupertinoColors, CupertinoDynamicColor, CupertinoTextThemeData, CupertinoTheme, CupertinoThemeData;
export 'src/toolbar.dart' show CupertinoToolbar, CupertinoToolbarItem;
