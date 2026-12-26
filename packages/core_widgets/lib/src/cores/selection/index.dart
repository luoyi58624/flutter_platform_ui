/// 文档选择与对象框选的公开入口。
library;

export 'box/index.dart' show BoxSelectable, BoxSelectionController, BoxSelection;
export 'core/core.dart' show LongPressSelection, SelectionAutoScrollConfig;
export 'docs/index.dart' show SelectionController, DocsSelection;

export 'core/boundary.dart' show SelectionBarrier;
export 'core/host.dart' show SelectionMenuPositioned;

export '../../styles/selection/handle/index.dart'
    show SelectionHandleBuilder, SelectionHandleDirection, SelectionHandleSpec, buildAndroidHandle, buildIosHandle;
export '../../styles/selection/index.dart' show SelectionStyle;
export '../../styles/selection/magnifier/index.dart'
    show SelectionMagnifierBuilder, buildAndroidMagnifier, buildIosMagnifier;
export '../../styles/selection/menu_state.dart'
    show SelectionMenuBuilder, SelectionMenuType, SelectionMenuState, SelectionMenuGeometry;
export '../../styles/selection/menus.dart' show SelectionMenus;
