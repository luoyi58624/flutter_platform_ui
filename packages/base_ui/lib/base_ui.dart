/// 可独立使用的组件与行为模型。样式、图标和装饰通过实例参数传入。
library;

export 'src/forms/button_group/button_group.dart'
    show
        ButtonGroup,
        ButtonGroupSelection,
        ButtonGroupItem,
        ButtonGroupItemState,
        ButtonGroupItemBuilder,
        ButtonGroupItemStyleBuilder;
export 'src/forms/checkbox/index.dart';
export 'src/overlays/dialog/actions.dart'
    show DialogActions, DialogActionsState, DialogActionsBuilder, DialogActionCallback;
export 'src/overlays/dialog/dialog.dart' show Dialog;
export 'src/overlays/drawer/index.dart';
export 'src/overlays/dropdown/index.dart' show Dropdown;
export 'src/primitives/group_box/index.dart' show GroupBox;
export 'src/forms/input/index.dart';
export 'src/navigation/layout/index.dart' show AppBar, BackButtonBuilder, BottomTabBar, BottomTabBarItem;
export 'src/data/list_tile/index.dart' show ListGroup, ListTile;
export 'src/overlays/menu_bar/menu_bar.dart' show MenuBar, MenuBarState, MenuBarItemState;
export 'src/overlays/notice/notice.dart' show Notice, NoticeController, NoticeBuilder;
export 'src/forms/picker/date_picker.dart' show DatePicker, DatePickerState;
export 'src/forms/picker/picker.dart' show Picker, PickerState, PickerOption, PickerOptionState, PickerResolution;
export 'src/forms/picker/picker_field.dart' show PickerField, PickerFieldState, PickerSession;
export 'src/forms/picker/time_picker.dart' show TimePicker, TimePickerState, TimePickerResolution;
export 'src/overlays/popup_menu/index.dart' show PopupMenu, PopupMenuItemsBuilder;
export 'src/forms/radio/index.dart';
export 'src/forms/select/select.dart' show Select, SelectState, SelectOption, SelectOptionState, SelectTriggerBuilder;
export 'src/forms/slider/index.dart';
export 'src/forms/switch/index.dart' show Switch, SwitchBuilder;
export 'src/data/table/index.dart';
export 'src/navigation/tabs/tabs.dart' show Tabs, TabsState, TabItem, TabItemState, TabStyleBuilder, TabBuilder;
export 'src/primitives/tag/index.dart';
export 'src/overlays/tooltip/index.dart' show Tooltip;
export 'src/data/tree/index.dart';

export 'src/foundation/models/label.dart' show LabelModel;
export 'src/foundation/models/option.dart' show Option;
export 'src/foundation/style_extensions.dart' show StyleTapExt, StyleLoadingExt;
export 'src/foundation/model_value.dart' show ModelValue, ModelValueMixin, ModelValueType;
export 'src/forms/form/index.dart';
export 'src/data/preview/index.dart' show Preview, PreviewController;
export 'src/navigation/scaffold/index.dart' show Scaffold, ScaffoldScope, ScaffoldState;
export 'src/overlays/context_menu/index.dart' show ContextMenu;
export 'src/overlays/menu/index.dart';
export 'src/overlays/overlay_transition.dart' show OverlayTransition;
export 'src/overlays/popup_bubble.dart' show PopupBubble;
export 'src/primitives/button/index.dart' show Button;
export 'src/primitives/card/index.dart' show Card;
export 'src/primitives/divider/index.dart' show Divider;
export 'src/primitives/progress/index.dart' show Progress, ProgressMotion, ProgressShape, ProgressValue;
export 'src/primitives/badge/index.dart' show Badge;
export 'src/primitives/loading/index.dart' show LoadingWidget;
export 'src/primitives/skeleton/index.dart' show Skeleton;
export 'src/primitives/watermark/index.dart' show Watermark;

// 保留原有浮层入口，兼容只导入 base_ui 的调用方。
export 'package:core_widgets/core_widgets.dart'
    show
        HoverIntent,
        HoverIntentMachine,
        LongPressIntent,
        Popup,
        PopupDismiss,
        PopupGeometry,
        PopupPlacement,
        PopupState,
        PopupTransition,
        PopupTrigger;
