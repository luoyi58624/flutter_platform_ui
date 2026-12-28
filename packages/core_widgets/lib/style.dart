/// @docImport 'src/cores/div/style/engin/engin.dart';
///
/// 样式入口。只导出样式、配置及其构建接口，不转导组件或 Flutter 的同名类型。
/// 引擎 [StyleEngin] 从 `cores.dart` 导入。计算逻辑见 [StyleEngin.evaluate]。
/// 与 Flutter 的绘制类型一起使用时，可用 `as style` 区分 Border、Transform 等名称。
library;

// 视图声明与解析结果
export 'src/styles/style/index.dart';

// 输入和菜单
export 'src/styles/caret.dart' show CaretStyle, CaretBlink;
export 'src/styles/menu.dart' show MenuStyle, MenuSlotPolicy, MenuStyleBuilder, MenuCheckIndicator;
export 'src/styles/menu/platform.dart' show PlatformMenuStyle;

// 选区反馈
export 'src/styles/selection/handle/index.dart'
    show SelectionHandleBuilder, SelectionHandleDirection, SelectionHandleSpec, buildAndroidHandle, buildIosHandle;
export 'src/styles/selection/index.dart' show SelectionStyle;
export 'src/styles/selection/magnifier/index.dart'
    show SelectionMagnifierBuilder, buildAndroidMagnifier, buildIosMagnifier;
export 'src/styles/selection/menu_state.dart'
    show SelectionMenuBuilder, SelectionMenuType, SelectionMenuState, SelectionMenuGeometry;
export 'src/styles/selection/menus.dart' show SelectionMenus;

// 基础组件样式
export 'src/styles/base/slider.dart' show SliderBuilder, SliderStyle;
export 'src/styles/base/table.dart' show TableStyle;
export 'src/styles/base/tree.dart' show TreeStyle;
