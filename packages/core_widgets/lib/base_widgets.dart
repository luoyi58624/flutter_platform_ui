/// 可独立使用的组件与行为模型。样式、图标和装饰通过实例参数传入。
library;

export 'src/base_widgets/basic/button.dart' show Button;
export 'src/base_widgets/basic/card.dart' show Card;
export 'src/base_widgets/forms/button_group/button_group.dart'
    show
        ButtonGroup,
        ButtonGroupSelection,
        ButtonGroupItem,
        ButtonGroupItemState,
        ButtonGroupItemBuilder,
        ButtonGroupItemStyleBuilder;
export 'src/base_widgets/forms/checkbox/index.dart';
export 'src/base_widgets/overlays/dialog/actions.dart'
    show DialogActions, DialogActionsState, DialogActionsBuilder, DialogActionCallback;
export 'src/base_widgets/overlays/dialog/dialog.dart' show Dialog;
export 'src/base_widgets/overlays/drawer/index.dart';
export 'src/base_widgets/overlays/dropdown.dart' show Dropdown;
export 'src/base_widgets/basic/group_box.dart' show GroupBox;
export 'src/base_widgets/forms/input/index.dart';
export 'src/base_widgets/navigation/layout/index.dart' show AppBar, BackButtonBuilder, BottomTabBar, BottomTabBarItem;
export 'src/base_widgets/data/list_tile/index.dart' show ListGroup, ListTile;
export 'src/base_widgets/overlays/menu_bar/menu_bar.dart' show MenuBar, MenuBarState, MenuBarItemState;
export 'src/base_widgets/overlays/notice.dart' show Notice, NoticeController, NoticeBuilder;
export 'src/base_widgets/forms/picker/date_picker.dart' show DatePicker, DatePickerState;
export 'src/base_widgets/forms/picker/picker.dart'
    show Picker, PickerState, PickerOption, PickerOptionState, PickerResolution;
export 'src/base_widgets/forms/picker/picker_field.dart' show PickerField, PickerFieldState, PickerSession;
export 'src/base_widgets/forms/picker/time_picker.dart' show TimePicker, TimePickerState, TimePickerResolution;
export 'src/base_widgets/overlays/popup_menu.dart' show PopupMenu, PopupMenuItemsBuilder;
export 'src/base_widgets/forms/radio/index.dart';
export 'src/base_widgets/forms/select/select.dart'
    show Select, SelectState, SelectOption, SelectOptionState, SelectTriggerBuilder;
export 'src/base_widgets/forms/slider/index.dart';
export 'src/base_widgets/forms/switch.dart' show Switch, SwitchBuilder;
export 'src/base_widgets/data/table/index.dart';
export 'src/base_widgets/navigation/tabs/tabs.dart'
    show Tabs, TabsState, TabItem, TabItemState, TabStyleBuilder, TabBuilder;
export 'src/base_widgets/basic/tag/index.dart';
export 'src/base_widgets/overlays/tooltip.dart' show Tooltip;
export 'src/base_widgets/data/tree/index.dart';

export 'src/base_widgets/foundation/models/label.dart' show LabelModel;
export 'src/base_widgets/foundation/models/option.dart' show Option;
export 'src/base_widgets/forms/form/index.dart';
export 'src/base_widgets/data/preview.dart' show Preview, PreviewController;
export 'src/base_widgets/navigation/scaffold.dart' show Scaffold, ScaffoldScope, ScaffoldState;
export 'src/base_widgets/overlays/context_menu.dart' show ContextMenu;
export 'src/base_widgets/overlays/overlay_transition.dart' show OverlayTransition;
export 'src/base_widgets/overlays/popup_bubble.dart' show PopupBubble;
export 'src/base_widgets/basic/divider.dart' show Divider;
export 'src/base_widgets/basic/badge.dart' show Badge;
export 'src/base_widgets/basic/loading.dart' show LoadingWidget;
export 'src/base_widgets/basic/skeleton.dart' show Skeleton;
export 'src/base_widgets/basic/watermark.dart' show Watermark;

// 保留双向绑定、快捷键、浮层、进度和样式扩展入口，兼容既有调用方。
export 'widgets.dart' show ModelValue, ModelValueMixin, ModelValueType;
export 'extensions.dart' show StyleLoadingExt, StyleTapExt;
export 'cores.dart'
    show
        HoverIntent,
        HoverIntentMachine,
        LongPressIntent,
        Menu,
        MenuItem,
        MenuItemBuilder,
        MenuItemStyleBuilder,
        MenuSlotPolicy,
        MenuStyle,
        MenuStyleBuilder,
        Popup,
        PopupDismiss,
        PopupGeometry,
        PopupPlacement,
        PopupState,
        PopupTransition,
        PopupTrigger,
        Progress,
        ProgressMotion,
        ProgressShape,
        ProgressValue,
        Shortcut;
