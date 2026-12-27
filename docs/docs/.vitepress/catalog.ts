// 组件总览、侧栏和 API 索引共用这份目录。具体类型从各参考页的锚点读取。
export const catalog = [
  {
    text: 'Material 2 · material2_ui',
    items: [
      {
        text: '安装与入门', link: '/material2_ui/',
        description: '装好组件预设和中文资源，运行第一个计数按钮。',
        keywords: 'M2Components Material2Root M2Button',
      },
      {
        text: '按钮、卡片与列表', link: '/material2_ui/basics',
        description: '选择份数，加入清单；用整行开关和独立操作做通知设置。',
        keywords: 'M2Button M2ButtonGroup M2IconButton M2Card M2Switch M2ListGroup M2ListTile M2Divider',
      },
      {
        text: '表单与选项', link: '/material2_ui/forms',
        description: '校验报名信息，限制人数，用单选、复选框和标签筛选。',
        keywords: 'M2Form M2FormItem M2Input M2InputNumber M2GroupBox M2Radio M2RadioGroup M2Checkbox M2CheckboxGroup M2Tag M2TagGroup',
      },
      {
        text: '下拉选择、日期与时间', link: '/material2_ui/pickers',
        description: '搜索城市、选择交通方式、联动省市，预约到店时间。',
        keywords: 'M2Select M2Picker M2DatePicker M2TimePicker',
      },
      {
        text: '进度、表格与树', link: '/material2_ui/data',
        description: '用滑块控制进度，勾选和排序文件，展开目录。',
        keywords: 'M2Slider M2Progress M2Table TableController M2Tree TreeController',
      },
      {
        text: '页面布局与导航', link: '/material2_ui/navigation',
        description: '组合顶栏和底栏，在页签之间保留编辑内容。',
        keywords: 'M2Scaffold M2AppBar M2MoreButton M2BottomTabBar M2Tabs M2Input.textarea',
      },
      {
        text: '菜单与工具栏', link: '/material2_ui/menus',
        description: '从菜单栏、更多按钮和右键执行同一命令，定制下拉面板。',
        keywords: 'M2MenuBar M2MenuItem M2Menu M2PopupMenu M2ContextMenu M2Dropdown M2FloatingToolbar',
      },
      {
        text: '提示、对话框与抽屉', link: '/material2_ui/feedback',
        description: '保存后短暂提示，归档后允许撤销，移动前请求确认。',
        keywords: 'M2Tooltip M2Toast M2Message M2DialogConfirm M2Drawer',
      },
    ].map(page => ({ ...page, topics: [], api: [] })),
  },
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
        description: '长按调整份数、关闭消息，折叠一组备份选项。',
        keywords: 'WinButton WinCommandButton WinTooltip WinRepeatButton WinInfoBar WinIcon WinGroupBox WinExpander WinRadio WinCheckbox',
      },
      {
        text: '输入、搜索与命令行', link: '/win_ui/input',
        description: '配置文件导出，输入关键词查看建议，用 Tab 补全文件名。',
        keywords: 'WinInput WinNumberBox WinComboBox WinSearchBox WinCommandLine WinTextBlock',
      },
      {
        text: '日历、时间与颜色', link: '/win_ui/pickers',
        description: '让月历和日期字段联动，再用色板选择或自定义颜色。',
        keywords: 'WinCalendar WinDatePicker WinTimePicker WinColorPalette WinHyperlink WinColorPicker',
      },
      {
        text: '菜单与对话框', link: '/win_ui/menus',
        description: '为文件提供右键操作、重命名校验和多页属性窗口。',
        keywords: 'WinMenuBar WinMenu WinMenuButton WinContextMenu WinPopupMenu WinListItem WinStockIcon WinDialog WinCommandLink WinPropertySheet WinPropertyRow',
      },
      {
        text: '侧栏、页签与编辑器', link: '/win_ui/navigation',
        description: '收起侧栏，新建多篇笔记，在状态栏显示当前文档。',
        keywords: 'WinNavigationView WinNavigationTile WinPersonPicture WinBadge WinDocumentTabs WinTabs WinTextEditor WinStatusBar WinStatusPart',
      },
      {
        text: '文件、表格与曲线', link: '/win_ui/data',
        description: '拖动分栏、沿路径返回、调整列宽，比较进度与历史值。',
        keywords: 'WinTree WinSplitView WinBreadcrumb WinDetailsView WinDetailsHeader WinHistoryChart WinProgressBar WinProgressRing WinSlider',
      },
      {
        text: '窗口与桌面', link: '/win_ui/desktop',
        description: '在任务栏恢复便笺，用磁贴和快捷操作搭建桌面面板。',
        keywords: 'WinWindowManager WinWindowHost WinTaskbar WinTaskButton WinTileGrid WinTileButton WinFlyoutSurface WinUniformGrid WinQuickAction',
      },
    ].map(page => ({ ...page, topics: [], api: [] })),
  },
  {
    text: '布局与显示',
    items: [
      {
        text: 'Div 视图',
        link: '/div/',
        description: '显示文字和图片，调整大小、间距和对齐方式。',
        topics: [
          { text: '点击与状态', link: '/div/interaction' },
          { text: '外观与动画', link: '/div/usage' },
          { text: '独立解析和渲染', link: '/div/engines' },
          { text: '挂载性能：100 行', link: '/div/performance' },
        ],
        api: [
          { text: 'Div API', link: '/div/api' },
          { text: '环境、焦点与语义', link: '/div/environment' },
          { text: '渲染与文本', link: '/div/render' },
          { text: 'Style API', link: '/div/style' },
          { text: '边框、绘制与变换', link: '/div/paint' },
          { text: '过渡与动画', link: '/div/motion' },
          { text: '样式解析与结果', link: '/div/resolved' },
        ],
      },
      {
        text: 'Scroll 滚动',
        link: '/scroll/',
        description: '从一排色块开始，按需构建长列表，在编辑器和表格中同时浏览行与列。',
        keywords: 'ScrollDriver VirtualList VirtualGrid VirtualMasonry TwoAxisScroll PageView NestedScroll',
        topics: [
          { text: '虚拟列表与网格', link: '/scroll/virtual' },
          { text: '双轴滚动', link: '/scroll/two-axis' },
          { text: '编辑器：长行与换行', link: '/scroll/editor' },
          { text: '表格：固定表头与列', link: '/scroll/table' },
          { text: '刷新、接力与分页', link: '/scroll/more' },
          { text: '滑动性能', link: '/scroll/performance' },
        ],
        api: [
          { text: 'Scroll API', link: '/scroll/api' },
          { text: '滚动位置与控制器', link: '/scroll/driver' },
          { text: '虚拟列表与网格', link: '/scroll/items' },
          { text: '双轴视口', link: '/scroll/axes' },
          { text: '滚动接力与分页', link: '/scroll/nested' },
          { text: '下拉刷新', link: '/scroll/refresh' },
          { text: '滚动条', link: '/scroll/bars' },
        ],
      },
    ],
  },
  {
    text: '交互与输入',
    items: [
      {
        text: 'EventEngin 事件引擎',
        link: '/event/',
        description: '给 Div 或自定义 RenderBox 加上点击、拖拽、滚轮和多指手势。',
        topics: [
          { text: '点击、长按与键盘', link: '/event/input' },
          { text: '拖动、滚轮与缩放', link: '/event/relay' },
        ],
        api: [
          { text: 'EventEngin API', link: '/event/engine' },
          { text: '引擎配置与回调', link: '/event/config' },
          { text: '事件详情', link: '/event/details' },
        ],
      },
    ],
  },
]

export const modules = catalog.flatMap(group => group.items)
