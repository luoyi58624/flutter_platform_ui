/// 内核样式。由 cores.dart 与 style.dart 共享，不依赖基础组件。
library;

// 视图声明与解析结果
export 'style/box_shadow.dart' show BoxShadow;
export 'style/style.dart'
    show
        Animation,
        AnimationDirection,
        AnimationFillMode,
        Border,
        BorderAlign,
        BorderSide,
        BorderStyle,
        Clipper,
        Filter,
        LinearGradient,
        Outline,
        PointerEvents,
        Style,
        StyleOptions,
        TextOptions,
        Transform,
        Transition,
        TransitionField,
        UserSelect;
export 'style/dimension.dart' show Dimension, LengthKind;
export 'style/resolved.dart' show ResolvedBox, ResolvedStyle, InheritedBox;
export '../cores/div/style/context.dart' show StyleContext;
export '../cores/div/style/resolved/inherited_vars.dart' show InheritedVars;

// 输入和菜单
export 'caret.dart' show CaretStyle, CaretBlink;
export 'menu.dart' show MenuStyle, MenuSlotPolicy, MenuStyleBuilder;
export 'menu/platform.dart' show PlatformMenuStyle;
export '../cores/menu/menu.dart' show MenuItemStyleBuilder;

// 选区反馈
export 'selection/handle/index.dart'
    show SelectionHandleBuilder, SelectionHandleDirection, SelectionHandleSpec, buildAndroidHandle, buildIosHandle;
export 'selection/index.dart' show SelectionStyle;
export 'selection/magnifier/index.dart' show SelectionMagnifierBuilder, buildAndroidMagnifier, buildIosMagnifier;
export 'selection/menu_state.dart'
    show SelectionMenuBuilder, SelectionMenuType, SelectionMenuState, SelectionMenuGeometry;
export 'selection/menus.dart' show SelectionMenus;
