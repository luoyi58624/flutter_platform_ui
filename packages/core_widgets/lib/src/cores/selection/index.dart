/// 文档选择与对象框选的公开入口。
library;

export '../../styles/selection.dart' show SelectionStyle;
export 'box/index.dart' show BoxSelectable, BoxSelectionController, BoxSelection;
export 'core/core.dart' show LongPressSelection, SelectionAutoScrollConfig;
export 'docs/index.dart' show SelectionController, DocsSelection;

export 'core/boundary.dart' show SelectionBarrier;
export 'core/host.dart' show SelectionMenuPositioned;
export 'style/magnifier/index.dart' show SelectionMagnifierBuilder, buildAndroidMagnifier, buildIosMagnifier;
export 'style/menus.dart' show SelectionMenus;
export 'style/menu_state.dart' show SelectionMenuBuilder, SelectionMenuType, SelectionMenuState, SelectionMenuGeometry;
