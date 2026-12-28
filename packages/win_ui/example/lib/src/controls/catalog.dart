import 'package:win_example/src/ui.dart';

import 'actions.dart';
import 'art.dart';
import 'charts.dart';
import 'choices.dart';
import 'data.dart';
import 'dates.dart';
import 'dialogs.dart';
import 'documents.dart';
import 'fields.dart';
import 'files.dart';
import 'flyouts.dart';
import 'menus.dart';
import 'navigation.dart';
import 'ordering.dart';
import 'paging.dart';
import 'paper.dart';
import 'rebar.dart';
import 'selection.dart';
import 'spectrum.dart';
import 'tiles.dart';
import 'typography.dart';
import 'values.dart';
import 'wizard.dart';
import 'workspace.dart';

/// 目录只保存不可变的控件声明。启动时按 id 新挂载，不为未打开的项目分配控制器或侦听器。
class const ControlSample(
  final String id,
  final String title,
  final WinSymbol icon,
  final String description,
  final List<String> classes,
  final Widget child, {
  final Size size = const .new(608, 454),
  final bool modern = false,
}) {
  bool matches(String query) =>
      title.contains(query) ||
      description.toLowerCase().contains(query) ||
      id.contains(query) ||
      classes.any((c) => c.toLowerCase().contains(query));

  String matchText(String query) => classes.where((c) => c.toLowerCase().contains(query)).firstOrNull ?? description;

  /// 中文、类名与深链接使用同一份目录，每项都是可单独打开的桌面窗口。
  static const all = <ControlSample>[
    .new(
      'actions',
      '按钮和命令',
      .pointer,
      '分割、下拉和命令链接',
      [
        'WinButton',
        'WinSplitButton',
        'WinDropDownButton',
        'WinRepeatButton',
        'WinToggleButton',
        'WinCommandLink',
        'WinHyperlink',
      ],
      ActionSample(),
      size: .new(630, 474),
    ),
    .new(
      'toggles',
      '选择和开关',
      .check,
      '复选框、单选框和开关',
      ['WinCheckbox', 'WinRadio', 'WinSwitch', 'WinGroupBox'],
      ToggleSample(),
      size: .new(562, 418),
    ),
    .new('inputs', '文本输入', .edit, '单行、多行和文字选择', ['WinInput', 'WinTextBlock'], InputSample()),
    .new(
      'fields',
      '专用输入框',
      .keyboard,
      '密码、快捷键和 IP 地址',
      ['WinPasswordBox', 'WinHotKeyBox', 'WinIpAddressBox'],
      FieldSample(),
      size: .new(550, 496),
    ),
    .new('choices', '组合框和搜索', .search, '单选、多选和搜索建议', ['WinComboBox', 'WinSearchBox'], ChoiceSample()),
    .new(
      'lists',
      '列表框',
      .list,
      '万行多选与复选列表',
      ['WinListBox', 'WinListSource', 'WinScrollFrame'],
      ListSample(),
      size: .new(648, 500),
    ),
    .new(
      'levels',
      '数值和进度',
      .sliders,
      '数字框、滑块和进度环',
      ['WinNumberBox', 'WinSlider', 'WinProgressBar', 'WinProgressRing'],
      LevelSample(),
      size: .new(532, 425),
    ),
    .new(
      'dates',
      '日期和时间',
      .calendar,
      '月历与时间选择器',
      ['WinCalendar', 'WinDatePicker', 'WinTimePicker'],
      DateSample(),
      size: .new(668, 478),
    ),
    .new(
      'rating',
      '区间和评分',
      .favorite,
      '双游标滑块和半星评分',
      ['WinRangeSlider', 'WinRatingControl'],
      RatingSample(),
      size: .new(552, 516),
      modern: true,
    ),
    .new(
      'colors',
      '颜色',
      .palette,
      '色板、光谱和透明度',
      ['WinColorPalette', 'WinColorPicker'],
      PaletteSample(),
      size: .new(508, 560),
      modern: true,
    ),
    .new(
      'bars',
      '命令栏',
      .taskView,
      '快速操作和溢出菜单',
      ['WinCommandBar', 'WinCommandButton', 'WinQuickAction', 'WinUniformGrid', 'WinStatusBar', 'WinTooltip'],
      BarSample(),
      size: .new(567, 438),
    ),
    .new(
      'menus',
      '菜单和右键菜单',
      .menu,
      '菜单栏、弹出和子菜单',
      ['WinMenu', 'WinMenuBar', 'WinContextMenu', 'WinPopupMenu', 'WinMenuButton'],
      MenuSample(),
      size: .new(578, 440),
    ),
    .new(
      'dialogs',
      '对话框和属性',
      .message,
      '消息、任务与属性页',
      ['WinMessageBox', 'WinTaskDialog', 'WinTaskCommand', 'WinDialog', 'WinPropertySheet', 'WinPropertyRow'],
      DialogSample(),
      size: .new(534, 467),
    ),
    .new(
      'data',
      '树和详细信息',
      .details,
      '目录、排序与分栏',
      [
        'WinTree',
        'WinDetailsView',
        'WinDetailsHeader',
        'WinSplitView',
        'WinSplitter',
        'WinBreadcrumb',
        'WinBreadcrumbItem',
      ],
      DataSample(),
      size: .new(692, 488),
    ),
    .new(
      'documents',
      '编辑器和页签',
      .document,
      '多文档与撤销记录',
      ['WinDocumentTabs', 'WinTextEditor', 'WinTabs'],
      DocumentSample(),
      size: .new(605, 478),
    ),
    .new('console', '命令行', .terminal, '历史、补全和中断', ['WinCommandLine'], ConsoleSample(), size: .new(585, 451)),
    .new(
      'navigation',
      '导航视图',
      .home,
      '侧栏和折叠面板',
      ['WinNavigationView', 'WinNavigationItem', 'WinNavigationTile', 'WinExpander'],
      NavigationSample(),
      size: .new(692, 464),
      modern: true,
    ),
    .new(
      'people',
      '联系人和通知',
      .people,
      '头像、徽标与信息条',
      ['WinPersonPicture', 'WinBadge', 'WinListItem', 'WinInfoBar'],
      PeopleSample(),
      size: .new(615, 404),
      modern: true,
    ),
    .new(
      'flyouts',
      '浮出面板和提示',
      .help,
      '方向、指引与浮出表单',
      ['WinFlyout', 'WinFlyoutSurface', 'WinTeachingTip'],
      FlyoutSample(),
      size: .new(555, 464),
      modern: true,
    ),
    .new(
      'icons',
      '图标和网格',
      .apps,
      '符号库与虚拟网格',
      ['WinGridView', 'WinStockIcon', 'WinIcon', 'WinStockSymbol', 'WinSymbol'],
      IconSample(),
      size: .new(646, 468),
    ),
    .new(
      'zoom',
      '图片和放大镜',
      .picture,
      '局部放大与平移',
      ['WinZoomView', 'WinMagnifier', 'WinScrollStrip', 'WinSelectionItem'],
      ZoomSample(),
      size: .new(625, 490),
    ),
    .new(
      'tiles',
      '磁贴和拖放',
      .tiles,
      '拖动排序与磁贴尺寸',
      ['WinTileGrid', 'WinTileItem', 'WinTileButton', 'WinDraggable'],
      TileSample(),
      size: .new(545, 466),
      modern: true,
    ),
    .new(
      'workspace',
      '窗口和任务栏',
      .taskView,
      '贴靠、预览与虚拟桌面',
      [
        'WinWindowHost',
        'WinWindow',
        'WinWindowPreview',
        'WinWindowThumbnail',
        'WinWorkspace',
        'WinWindowManager',
        'WinTaskbar',
        'WinTaskButton',
        'WinWindowPeek',
        'WinTitleBarStyle',
      ],
      WorkspaceSample(),
      size: .new(660, 524),
    ),
    .new('charts', '历史曲线', .graph, '双曲线与资源监视器', ['WinHistoryChart'], ChartSample(), size: .new(584, 438)),
    .new('keypad', '数字键盘', .calculator, '键帽、退格和长按', ['WinKeycap'], KeypadSample(), size: .new(353, 489), modern: true),
    .new(
      'selection',
      '选择栏和单选组',
      .print,
      '纸张和颜色预览',
      ['WinSelectorBar', 'WinRadioButtons'],
      SelectionSample(),
      size: .new(554, 459),
      modern: true,
    ),
    .new(
      'album',
      '翻页相册',
      .panorama,
      '滑动浏览和圆点翻页',
      ['WinFlipView', 'WinPipsPager'],
      AlbumSample(),
      size: .new(544, 452),
      modern: true,
    ),
    .new(
      'paging',
      '页码导航',
      .document,
      '百万条数据按页加载',
      ['WinPagerControl'],
      PagingSample(),
      size: .new(566, 468),
      modern: true,
    ),
    .new(
      'rebar',
      '可拖动工具栏',
      .sliders,
      '分区排序与荧光笔',
      ['WinRebar', 'WinRebarBand', 'WinToggleSplitButton', 'WinBarCommand'],
      RebarSample(),
      size: .new(562, 399),
      modern: true,
    ),
    .new('wizard', '备份向导', .sync, '逐步确认设置', ['WinWizard', 'WinWizardPage'], WizardSample(), size: .new(550, 432)),
    .new(
      'spectrum',
      '颜色光谱',
      .palette,
      '色轮与 HSV 通道',
      ['WinColorSpectrum', 'WinSpectrumShape'],
      SpectrumSample(),
      size: .new(596, 482),
      modern: true,
    ),
    .new(
      'rich',
      '写字板',
      .edit,
      '富文本格式、跨行选区与撤销',
      ['WinRichEditBox', 'WinRichEditBoxState', 'WinTextFormat', 'WinTextRun', 'WinTextEffect'],
      RichSample(),
      size: .new(640, 464),
    ),
    .new(
      'fonts',
      '字体和字形',
      .language,
      '字体预览、颜色和字号',
      ['WinFontDialog', 'WinSimpleComboBox'],
      FontSample(),
      size: .new(570, 422),
    ),
    .new('ordering', '拖动排序', .list, '按鼠标、键盘或按钮调整目录顺序', ['WinDragListBox'], OrderingSample(), size: .new(484, 446)),
    .new(
      'paper',
      '页面设置',
      .document,
      '纸张、方向与毫米页边距',
      ['WinPageSetupDialog', 'WinPagePreview', 'WinPageSettings', 'WinPaperSize'],
      PaperSample(),
      size: .new(566, 438),
    ),
    .new(
      'print',
      '打印',
      .print,
      '打印范围、逐份顺序和页面属性',
      ['WinPrintDialog', 'WinPrinter', 'WinPrintRequest'],
      PrintSample(),
      size: .new(546, 432),
    ),
    .new(
      'files',
      '文件对话框',
      .folder,
      '打开、另存为和选择文件夹',
      ['WinFileDialog', 'WinFileDialogMode'],
      FileSample(),
      size: .new(610, 462),
    ),
    .new(
      'interval',
      '日期范围',
      .calendar,
      '跨月拖选、反向框选与键盘扩展',
      ['WinRangeCalendar', 'WinDateRange'],
      IntervalSample(),
      size: .new(596, 452),
    ),
  ];
}
