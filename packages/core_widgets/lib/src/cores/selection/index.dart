/// 文档选择与对象框选的公开入口。
library;

export 'box/index.dart' show BoxSelectable, BoxSelectionController, BoxSelection;
export 'core/core.dart' show LongPressSelection, SelectionAutoScrollConfig;
export 'docs/index.dart' show SelectionController, DocsSelection;

export 'core/boundary.dart' show SelectionBarrier;
export 'core/host.dart' show SelectionMenuPositioned;
export 'feedback/global_config.dart' show SelectionGlobalConfig, SelectionMenuBuilder;
export 'feedback/menu_state.dart' show SelectionMenuType, SelectionMenuState, SelectionMenuGeometry;
export 'feedback/handle_style.dart' show SelectionHandleStyle, SelectionHandleDirection, SelectionHandleSpec;
export 'feedback/magnifier_style.dart' show MagnifierStyle;
