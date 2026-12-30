type Page = {
  text: string
  link: string
  description: string
  keywords?: string
  topics?: { text: string; link: string }[]
}
type Section = { text: string; items: Page[] }

// 每个包的安装页、示例筛选和侧栏使用相同的归类。
export const core: Section[] = [
  {
    text: 'cores',
    items: [
      {
        text: '安装与入门', link: '/guide/',
        description: '从一个能点击的 Div 开始，给组件和浮层提供运行环境。',
        keywords: 'WidgetsApp ComponentProvider Components',
      },
      {
        text: 'Div 视图', link: '/div/',
        description: '排版文字、调整间距，给按钮加上按压反馈和过渡动画。',
        keywords: 'Style Transition 主题 断点 DivElement StyleEngin RenderDiv',
        topics: [
          { text: '点击与状态', link: '/div/interaction' },
          { text: '外观与动画', link: '/div/usage' },
          { text: '独立解析和渲染', link: '/div/engines' },
          { text: 'Div 性能测试', link: '/div/performance' },
        ],
      },
      {
        text: 'Scroll 滚动', link: '/scroll/',
        description: '滚动、刷新与分页，按行定位十万条记录，同时浏览行与列。',
        keywords: 'ScrollState Scroll.single Scroll.viewport viewportBuilder VirtualList VirtualGrid VirtualMasonry scrollAxis overflowX overflowY PageView NestedScroll Refresher Scrollbar',
        topics: [
          { text: '虚拟列表与网格', link: '/scroll/virtual' },
          { text: '溢出与二维拖动', link: '/scroll/two-axis' },
          { text: '自定义视口', link: '/scroll/viewport' },
          { text: '编辑器：换行与按行定位', link: '/scroll/editor' },
          { text: '表格：固定行列与按行键定位', link: '/scroll/table' },
          { text: '刷新、接力与分页', link: '/scroll/more' },
          { text: '滑动性能', link: '/scroll/performance' },
        ],
      },
      {
        text: 'Popup 浮层', link: '/core_widgets/popup',
        description: '对齐按钮、跟随指针，手动控制面板开合和过渡。',
        keywords: 'PopupPlacement PopupTrigger PopupTransition PopupState 悬停 长按 右键 弹窗',
      },
      {
        text: 'DocsSelection 文本选中', link: '/core_widgets/selection',
        description: '跨段选择、排除装饰文字、全选与复制，对比鼠标框选对象。',
        keywords: 'SelectionController BoxSelection BoxSelectable userSelect 选区',
      },
      {
        text: 'Editable 文本编辑', link: '/core_widgets/editable',
        description: '从输入和选区到语法高亮、文档补丁、组字与撤销历史。',
        keywords: 'EditableState editingValue inputRules inlineRules EditBuffer FlatDocument 密码 输入法 光标 格式化 撤销 重做',
        topics: [
          { text: '输入、焦点与剪贴板', link: '/core_widgets/editable-input' },
          { text: '光标、选区与高亮', link: '/core_widgets/editable-rendering' },
          { text: '文档、组字与历史', link: '/core_widgets/editable-document' },
          { text: 'Editable API 索引', link: '/core_widgets/editable-api' },
        ],
      },
      {
        text: 'EventEngin 事件', link: '/event/',
        description: '用点击、键盘、拖动、滚轮和多指手势控制 Div 或 RenderBox。',
        topics: [
          { text: '点击、长按与键盘', link: '/event/input' },
          { text: '拖动、滚轮与缩放', link: '/event/relay' },
        ],
      },
    ],
  },
  {
    text: 'base_widgets',
    items: [
      {
        text: 'Button 按钮', link: '/core_widgets/base_widgets/button',
        description: '从可点击的文字开始，定制主按钮、禁用状态和整行操作。',
      },
      {
        text: 'Switch 开关', link: '/core_widgets/base_widgets/switch',
        description: '从开关值开始，绘制轨道和滑块，试试拖动和异步确认。',
      },
      {
        text: 'ButtonGroup 按钮组', link: '/core_widgets/base_widgets/button-group',
        description: '单选对齐方向，多选文字效果，自定义选中项。',
      },
      {
        text: 'Radio、Checkbox 与 Tag', link: '/core_widgets/base_widgets/choices',
        description: '组合单选、复选和标签，比较选项互斥、混选和禁用。',
        keywords: 'RadioGroup CheckboxGroup TagGroup 单选框 复选框',
      },
      {
        text: 'Input 文本与数字', link: '/core_widgets/base_widgets/input',
        description: '填写名称和数量，切换多行输入、添加前后缀和步进操作。',
        keywords: 'InputNumber textarea 输入框',
      },
      {
        text: 'Form 表单', link: '/core_widgets/base_widgets/form',
        description: '绑定字段，检查必填项、提交和重置。',
        keywords: 'FormItem FormRule RequiredFormRule',
      },
      {
        text: 'Slider 滑块', link: '/core_widgets/base_widgets/slider',
        description: '调整单个数值或一段范围，定制轨道、刻度与提示。',
        keywords: 'SliderMark 范围',
      },
      {
        text: 'Select 与 Picker 选择器', link: '/core_widgets/base_widgets/pickers',
        description: '从列表中单选或多选，组合联动选项、日期与时间。',
        keywords: 'DatePicker TimePicker PickerField 下拉',
      },
      {
        text: 'Card 卡片与列表', link: '/core_widgets/base_widgets/list',
        description: '用标题、分隔线和行尾操作组织一组设置。',
        keywords: 'ListGroup ListTile Divider GroupBox',
      },
      {
        text: 'Badge 标记与占位', link: '/core_widgets/base_widgets/status',
        description: '添加角标、水印、加载指示器和骨架屏。',
        keywords: 'Watermark LoadingWidget Skeleton 徽标',
      },
      {
        text: 'Tabs 页签与导航', link: '/core_widgets/base_widgets/navigation',
        description: '从简单页签开始，组合顶栏、正文和底部导航。',
        keywords: 'Scaffold safeArea 安全区 AppBar BottomTabBar',
      },
      {
        text: 'Tree 树', link: '/core_widgets/base_widgets/data',
        description: '展开和折叠目录，定制节点、缩进和选中行。',
        keywords: 'TreeController',
      },
      {
        text: 'Table 表格', link: '/core_widgets/base_widgets/table',
        description: '从选列和排序到行操作、布局缓存、事件与换肤。',
        keywords: 'TableController TableStyle TableColumn TableEvent rowKey summaryBuilder Editable 固定行 固定列 自适应行高',
        topics: [
          { text: '表头、单元格与排序', link: '/core_widgets/base_widgets/table-columns' },
          { text: '行列操作与布局缓存', link: '/core_widgets/base_widgets/table-state' },
          { text: '交互事件与样式', link: '/core_widgets/base_widgets/table-view' },
          { text: 'Table API 索引', link: '/core_widgets/base_widgets/table-api' },
        ],
      },
      {
        text: 'Tooltip 提示与菜单', link: '/core_widgets/base_widgets/menus',
        description: '悬停提示、弹出菜单、自定义下拉内容和右键命令。',
        keywords: 'Dropdown PopupMenu ContextMenu MenuBar PopupBubble',
      },
      {
        text: 'Dialog 对话框与抽屉', link: '/core_widgets/base_widgets/overlays',
        description: '从抽屉选择内容，确认操作后显示可关闭的通知。',
        keywords: 'Drawer DialogActions Notice OverlayTransition',
      },
      {
        text: 'Preview 预览', link: '/core_widgets/base_widgets/preview',
        description: '缩放、移动并复位画布，给预览加一排控制按钮。',
        keywords: 'PreviewController',
      },
    ],
  },
]

export const material: Section[] = [
  {
    text: 'Android · android_ui',
    items: [
      {
        text: '安装与入门', link: '/android_ui/',
        description: '运行计数按钮，在同一份表单上切换 Material 2 和 Material 3。',
        keywords: 'AndroidComponents AndroidVersion AndroidButton Material 2 Material 3 M2 M3',
      },
      {
        text: '按钮、卡片与列表', link: '/android_ui/basics',
        description: '选择份数，加入清单；用整行开关和独立操作做通知设置。',
        keywords: 'AndroidButton AndroidButtonGroup AndroidTheme ThemeType 局部主题色 AndroidIconButton 波纹 withRipple hoverOpacity rippleOpacity AndroidCard AndroidSwitch AndroidListGroup AndroidListTile AndroidDivider',
      },
      {
        text: '表单与选项', link: '/android_ui/forms',
        description: '校验报名信息，限制人数，用单选、复选框和标签筛选。',
        keywords: 'AndroidForm AndroidFormItem AndroidInput AndroidInputNumber AndroidGroupBox AndroidRadio AndroidRadioGroup AndroidCheckbox AndroidCheckboxGroup AndroidTag AndroidTagGroup',
      },
      {
        text: '下拉选择、日期与时间', link: '/android_ui/pickers',
        description: '搜索城市、选择交通方式、联动省市，预约到店时间。',
        keywords: 'AndroidSelect AndroidPicker AndroidDatePicker AndroidTimePicker',
      },
      {
        text: '进度、表格与树', link: '/android_ui/data',
        description: '用滑块控制进度，勾选和排序文件，展开目录。',
        keywords: 'AndroidSlider AndroidSlider.range AndroidProgress AndroidTable TableController AndroidTree TreeController',
      },
      {
        text: '页面布局与导航', link: '/android_ui/navigation',
        description: '组合顶栏和底栏，在页签之间保留编辑内容。',
        keywords: 'Scaffold AndroidAppBar AndroidMoreButton AndroidBottomTabBar AndroidTabs AndroidInput.textarea',
      },
      {
        text: '菜单与工具栏', link: '/android_ui/menus',
        description: '从菜单栏、更多按钮和右键执行同一命令，定制下拉面板。',
        keywords: 'AndroidMenuBar AndroidMenuItem AndroidMenu AndroidPopupMenu AndroidContextMenu AndroidDropdown AndroidFloatingToolbar',
      },
      {
        text: '提示、对话框与抽屉', link: '/android_ui/feedback',
        description: '保存后短暂提示，归档后允许撤销，移动前请求确认。',
        keywords: 'AndroidTooltip AndroidToast AndroidMessage AndroidDialog AndroidDialogConfirm AndroidDrawer',
      },
    ],
  },
]

export const windows: Section[] = [
  {
    text: 'Windows · win_ui',
    items: [
      {
        text: '安装与入门', link: '/win_ui/',
        description: '安装 Windows 组件，运行计数按钮，对比平面与 Aero 外观。',
        keywords: 'WinComponents WinButton WinSwitch',
      },
      {
        text: '按钮与设置', link: '/win_ui/controls',
        description: '长按连发、拆分按钮、单选网格、半星评分和折叠选项。',
        keywords: 'WinButton WinCommandButton WinToggleButton WinDropDownButton WinRebar WinToggleSplitButton 工具带 WinSplitButton WinSelectorBar WinRadioButtons WinRatingControl WinTooltip WinRepeatButton WinInfoBar WinIcon WinGroupBox WinExpander WinRadio WinCheckbox',
      },
      {
        text: '输入、搜索与命令行', link: '/win_ui/input',
        description: '输入密码、地址与快捷键，用 Tab 补全文件名。',
        keywords: 'WinInput WinNumberBox WinComboBox WinSearchBox WinCommandLine WinTextBlock WinSimpleComboBox 常开组合框 WinPasswordBox WinHotKeyBox WinIpAddressBox WinKeycap',
      },
      {
        text: '日历、时间与颜色', link: '/win_ui/pickers',
        description: '联动日历与时间，拖选日期范围，对比方形和环形色谱。',
        keywords: 'WinCalendar WinDatePicker WinTimePicker WinColorPalette WinHyperlink WinColorPicker WinColorSpectrum WinRangeCalendar WinDateRange',
      },
      {
        text: '菜单与对话框', link: '/win_ui/menus',
        description: '组合命令栏、右键菜单、教学提示和多页属性窗口。',
        keywords: 'WinCommandBar WinFlyout WinTaskDialog WinTaskCommand WinTeachingTip WinMenuBar WinMenu WinMenuButton WinContextMenu WinPopupMenu WinListItem WinStockIcon WinDialog WinCommandLink WinPropertySheet WinPropertyRow',
      },
      {
        text: '侧栏、页签与编辑器', link: '/win_ui/navigation',
        description: '收起侧栏，翻页浏览，编辑富文本和多篇笔记。',
        keywords: 'WinNavigationView WinNavigationTile WinPersonPicture WinBadge WinDocumentTabs WinTabs WinScrollFrame WinScrollStrip WinFlipView WinPagerControl WinPipsPager WinRichEditBox WinTextEditor WinStatusBar WinStatusPart',
      },
      {
        text: '文件、表格与曲线', link: '/win_ui/data',
        description: '勾选网格、拖动排序、调整列宽，比较区间与进度。',
        keywords: 'WinListBox WinGridView WinDragListBox WinRangeSlider WinTree WinSplitView WinBreadcrumb WinDetailsView WinDetailsHeader WinHistoryChart WinProgressBar WinProgressRing WinSlider',
      },
      {
        text: '窗口与桌面', link: '/win_ui/desktop',
        description: '恢复便笺窗口，组合磁贴与快捷操作，缩放预览和放大镜。',
        keywords: 'WinWindowManager WinWindowHost WinTaskbar WinTaskButton WinTileGrid WinTileButton WinFlyoutSurface WinUniformGrid WinQuickAction WinMagnifier WinPagePreview WinZoomView',
      },
    ],
  },
]

export const ios: Section[] = [
  {
    text: 'iOS · ios_ui',
    items: [
      {
        text: '安装与入门', link: '/ios_ui/',
        description: '安装 CupertinoComponents，运行第一个计数按钮。',
        keywords: 'ComponentProvider CupertinoVersion ios18 ios26',
      },
      {
        text: 'CupertinoButton 按钮', link: '/ios_ui/button',
        description: '切换 iOS 18 和 26，比较普通按钮、填充按钮与按压反馈。',
        keywords: 'CupertinoButton.filled 玻璃 Liquid Glass block 整行 disabled 禁用',
      },
      {
        text: '开关、滑块与分段选择', link: '/ios_ui/controls',
        description: '用分段选择器切换外观，开关控制音量滑块，保留当前设置。',
        keywords: 'CupertinoSwitch CupertinoSlider CupertinoSegmentedControl ButtonGroupItem modelValue step',
      },
      {
        text: 'CupertinoActivityIndicator 加载指示器', link: '/ios_ui/activity_indicator',
        description: '开始或暂停加载动画，保留组件占位和读屏描述。',
        keywords: 'CupertinoActivityIndicator 进度 菊花 loading animating radius',
      },
      {
        text: '输入框与搜索框', link: '/ios_ui/fields',
        description: '重命名旅行清单、实时筛选地点，清除查询后继续输入。',
        keywords: 'CupertinoTextField CupertinoSearchTextField textarea 密码框 多行 clearable modelValue',
      },
      {
        text: '导航栏与底部标签栏', link: '/ios_ui/navigation',
        description: '切换标签、打开详情并返回，比较两套外观和底部安全区。',
        keywords: 'CupertinoNavigationBar CupertinoTabBar BottomTabBarItem 返回 顶栏 底栏 Tab',
      },
      {
        text: 'CupertinoSheet 模态页面', link: '/ios_ui/sheet',
        description: '从底部展开行程编辑器，上一页随拖动缩放，列表和半高面板连续滚动。',
        keywords: 'CupertinoSheetRoute CupertinoSheetDetent 半屏 弹窗 下拉 关闭 detents',
      },
      {
        text: 'CupertinoApp 应用与页面栈', link: '/ios_ui/app',
        description: '在不同标签下保留独立历史，试用边缘滑动返回、重选和明暗切换。',
        keywords: 'CupertinoPageScaffold CupertinoTheme CupertinoColors CupertinoPageRoute CupertinoTabController CupertinoTabScaffold CupertinoTabView 侧滑 返回 路由',
      },
      {
        text: '大标题与下拉刷新', link: '/ios_ui/scroll_view',
        description: '上推折叠大标题，回到顶部刷新收件箱，对比 Scroll 和 Sliver。',
        keywords: 'CupertinoScrollView CupertinoSliverScrollView CupertinoSliverNavigationBar CupertinoScrollbar CupertinoSliverRefreshControl 滚动条 吸顶 惯性',
      },
      {
        text: '单选、多选与步进器', link: '/ios_ui/choice',
        description: '选择票种和附加服务，长按、滑选调整乘客数量。',
        keywords: 'CupertinoChoice CupertinoCheckbox CupertinoCheckboxGroup CupertinoRadio CupertinoRadioGroup CupertinoStepper 复选框 计数器 数量 加减',
      },
      {
        text: 'CupertinoForm 表单', link: '/ios_ui/form',
        description: '填写行程表单，验证必填项，提交后重置模型。',
        keywords: 'CupertinoFormState CupertinoFormRow CupertinoFormSection CupertinoTextFormFieldRow FormRule 输入行 验证 规则 重置',
      },
      {
        text: 'CupertinoCalendar 月历', link: '/ios_ui/calendar',
        description: '翻月、切换年份，排除周末和不可用日期。',
        keywords: '日历 年份网格 日期 工作日',
      },
      {
        text: '时钟与计时器', link: '/ios_ui/time_picker',
        description: '调整 12 小时制时钟、跨年日程或一段时长。',
        keywords: 'CupertinoDatePickerMode CupertinoTimePicker CupertinoTimerPicker 分秒 时间滚轮 步长',
      },
      {
        text: '确认式字段与级联滚轮', link: '/ios_ui/picker_field',
        description: '选择城市和出发时间，点完成后再写入表单。',
        keywords: 'CupertinoPickerField CupertinoDatePickerField CupertinoTimePickerField CupertinoMultiPicker CupertinoPickerDefaultSelectionOverlay 联动 多列 草稿',
      },
      {
        text: 'CupertinoSwipeActions 侧滑与折叠', link: '/ios_ui/swipe_actions',
        description: '滑出操作并滑选，归档或撤销邮件，折叠带未读徽章的列表。',
        keywords: 'CupertinoSwipeAction CupertinoSwipeActionsController CupertinoSwipeSide CupertinoExpansionTile CupertinoExpansionTileController CupertinoListTileChevron CupertinoDivider CupertinoBadge 收件箱 分隔线 侧滑 全滑 折叠 徽章',
      },
      {
        text: 'CupertinoMenuButton 下拉菜单与气泡', link: '/ios_ui/menu',
        description: '点按锚点展开分级命令、筛选气泡和长按提示。',
        keywords: 'CupertinoMenuAnchor CupertinoMenuItem CupertinoPopover CupertinoPopupSurface CupertinoTooltip 弹出层 分组 下拉菜单 气泡 提示',
      },
      {
        text: 'CupertinoToolbar 工具栏', link: '/ios_ui/toolbar',
        description: '按住在工具间滑选，缩窄后从更多菜单访问收起的命令。',
        keywords: 'CupertinoToolbarItem 玻璃 分组 滑选 溢出 更多 操作',
      },
      {
        text: 'CupertinoDialogRoute 自定义模态路由', link: '/ios_ui/popup_route',
        description: '为自定义弹窗和底部面板选择路由，带类型地返回用户的决定。',
        keywords: 'CupertinoModalPopupRoute CupertinoDialogAction CupertinoAlertDialog CupertinoPopupSurface 模态弹层 自定义对话框 多选项',
      },
      {
        text: 'CupertinoProgressView 任务进度', link: '/ios_ui/progress',
        description: '条形缓冲、环形计数和不确定进度。',
        keywords: '进度条 进度环 下载 缓冲 circular',
      },
      {
        text: 'CupertinoBanner 通知与空状态', link: '/ios_ui/feedback',
        description: '归档、上滑关闭、撤销以及不拦截点击的底部提示。',
        keywords: 'CupertinoLabel CupertinoContentUnavailableView CupertinoToast 标签 空白页 搜索无结果 提示 反馈 横幅',
      },
      {
        text: 'CupertinoTabs 页内标签', link: '/ios_ui/tabs',
        description: '拖出标题区继续滑选，松手后切换正文；标题过多时滚动浏览。',
        keywords: 'CupertinoTabs TabItem 标签栏 页签 越界跟随 横向滚动 保活',
      },
      {
        text: 'CupertinoPageView 分页画廊', link: '/ios_ui/pages',
        description: '按需翻页、可滑选的分页指示器与连续进度。',
        keywords: 'CupertinoPageView CupertinoPageControl PageDriver 圆点 分页 翻页',
      },
      {
        text: 'CupertinoRangeSlider 区间滑块', link: '/ios_ui/range_slider',
        description: '调节上下限，选择实时写入或只在松手时提交。',
        keywords: 'CupertinoRangeSlider CupertinoSlider 范围 双端点 区间滑块',
      },
      {
        text: 'CupertinoColorWell 取色器', link: '/ios_ui/color_picker',
        description: '在色环面板中确认颜色，或用嵌入式网格、光谱和通道滑块调色。',
        keywords: 'CupertinoColorPicker CupertinoColorWell color palette spectrum HSV RGB hex 颜色 色板 透明度',
      },
      {
        text: 'CupertinoTextSelectionToolbar 文本选择', link: '/ios_ui/text_selection',
        description: '长按拖选、镜框跟手和选区工具栏，支持追加文字替换命令。',
        keywords: 'CupertinoSelectionStyle CupertinoMagnifier CupertinoTextSelectionToolbar DocsSelection 放大镜 复制 剪切 粘贴 编辑',
      },
      {
        text: 'CupertinoNavigationSplitView 分栏导航', link: '/ios_ui/split_view',
        description: '在侧边栏双栏布局和可侧滑返回的页面栈之间切换，保留当前编辑状态。',
        keywords: 'CupertinoSidebar CupertinoSidebarItem CupertinoNavigationSplitView 分屏 主从导航 sidebar iPad',
      },
      {
        text: 'CupertinoActionSheet 操作菜单', link: '/ios_ui/action_sheet',
        description: '从底部选择操作，区分置顶、移除与取消。',
        keywords: 'CupertinoActionSheetAction 操作表 action sheet 弹层 危险操作 取消',
      },
      {
        text: 'CupertinoDatePicker 日期选择器', link: '/ios_ui/date_picker',
        description: '联动年、月、日三列，试试闰年、月末和起止日期。',
        keywords: '日期滚轮 年月日 minimumDate maximumDate',
      },
      {
        text: 'CupertinoPicker 滚轮选择器', link: '/ios_ui/picker',
        description: '滚动选择出发时间，自动跳过已满的班次。',
        keywords: 'PickerOption 滚动 选择 吸附 itemExtent disabled',
      },
      {
        text: 'CupertinoAlertDialog 确认对话框', link: '/ios_ui/alert_dialog',
        description: '区分确认与取消，处理异步检查和危险操作。',
        keywords: '弹窗 提示框 对话框 删除 onConfirm onCancel',
      },
      {
        text: 'CupertinoContextMenu 长按菜单', link: '/ios_ui/context_menu',
        description: '触屏长按或鼠标右击笔记，选择置顶或归档。',
        keywords: 'CupertinoContextMenuAction 上下文菜单 右键菜单 子菜单',
      },
      {
        text: 'CupertinoListSection 设置列表', link: '/ios_ui/list_section',
        description: '按组排列设置行，组合开关、滚轮和保存确认。',
        keywords: 'CupertinoListTile insetGrouped 行 分组 设置列表 trailing',
      },
    ],
  },
]

export const packages = [
  { name: 'core_widgets', paths: ['core_widgets', 'guide', 'div', 'scroll', 'event'], groups: core },
  { name: 'android_ui', paths: ['android_ui'], groups: material },
  { name: 'win_ui', paths: ['win_ui'], groups: windows },
  { name: 'ios_ui', paths: ['ios_ui'], groups: ios },
]
