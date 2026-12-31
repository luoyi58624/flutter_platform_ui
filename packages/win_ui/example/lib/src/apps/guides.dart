part of 'edge.dart';

/// 帮助链接直接返回对应系统页面。内容只描述示例中可以实际操作的功能。
extension _Guides on _Edge {
  Widget _openSetting(SettingPage page) => WinHyperlink(
    '打开“${page.title}”设置',
    key: ValueKey('guide-open-${page.name}'),
    leading: WinIcon(page.icon, color: link),
    onPressed: () => s.launch(.settings, page: page.name),
  );

  Widget _guide(DeskApp app) {
    final (intro, tips, pages) = switch (app) {
      .controls => (
        '在相互独立的窗口中试用 Windows 控件。',
        [('查找控件', '按 Ctrl+F，输入“按钮”或 WinButton 等类名，按回车打开匹配的示例。'), ('比较效果', '分别打开不同类别后，可以把窗口拖到屏幕两侧对照。每个窗口单独保留选择和输入。')],
        [SettingPage.display, SettingPage.themes],
      ),
      .explorer => (
        '在此电脑、快速访问和回收站之间浏览文件。',
        [
          ('打开位置', '按 Alt+D 输入路径，例如“图片\\壁纸”。按住 Alt 并按左右箭头可以后退和前进。'),
          ('管理文件', '选中项目后按 F2 重命名，按 Ctrl+C、Ctrl+V 复制。把文件拖到另一文件夹也可以移动它。'),
          ('查找并还原', '在搜索框输入 *.txt 查找文档。误删的文件可以在回收站中右键还原。'),
        ],
        [SettingPage.storage, SettingPage.defaults, SettingPage.indexing],
      ),
      .tasks => (
        '查看当前桌面的应用、进程、服务和模拟设备负载。',
        [
          ('切换视图', '选择“详细信息”可以展开完整视图。点击进程左侧的箭头可查看应用的各个窗口。'),
          ('定位开销', '点击 CPU 或内存列标题按占用率排序，在“性能”中选择设备查看历史变化。'),
          ('管理任务', '右键打开文件所在位置，或从文件菜单运行新任务。结束任务只会关闭此示例的窗口。'),
        ],
        [SettingPage.startup, SettingPage.networkUsage],
      ),
      .resources => (
        '按进程查看示例桌面的处理器、内存、磁盘和网络开销。',
        [
          ('筛选进程', '勾选一个或多个映像名称，其他表格只显示所选进程的活动。再次单击复选框可以取消筛选。'),
          ('查找句柄', '在 CPU 页的“关联的句柄”中输入文件名或窗口标题。双击结果可切换到任务管理器。'),
          ('比较负载', '拖动图表区的分隔线调整宽度，使用“视图”切换图表大小。按 F5 可以手动采样。'),
        ],
        [SettingPage.startup, SettingPage.networkUsage],
      ),
      .settings => (
        '从系统主页进入分类，或直接键入你要更改的选项。',
        [('查找选项', '输入“分辨率”“主题”或“蓝牙”，选择建议即可进入对应页面。'), ('返回', '选择左上角的返回按钮，或按 Alt+向左键回到上一页。主页会保留本次会话中的更改。')],
        [SettingPage.display, SettingPage.themes, SettingPage.start],
      ),
      .notepad => (
        '在不同窗口中分别编辑虚拟磁盘上的文本文档。',
        [('编辑', '按 Ctrl+F 查找，按 F3 查找下一处。要按行定位，请按 Ctrl+G。'), ('保存', '按 Ctrl+S 保存。标题中的星号表示有未保存的内容。关闭窗口之前可以保存、放弃或取消。')],
        [SettingPage.defaults, SettingPage.clipboard],
      ),
      .calculator => (
        '用鼠标或键盘输入算式，展开窗口可同时查看历史记录。',
        [('切换模式', '按 Alt+1 切换到标准计算器，按 Alt+2 进入科学计算器。'), ('记忆', '使用 MS 保存当前数值，使用 MR 调出；按 Ctrl+C 复制显示结果。')],
        [SettingPage.text],
      ),
      .calendar => (
        '月历、周视图和任务栏时钟共享日程。',
        [('定位日期', '在月历中用方向键选日，按 Page Up 或 Page Down 翻月。'), ('管理事件', '选择“新建事件”设置时间、地点和提醒。锁屏界面可以显示当天的日程。')],
        [SettingPage.date, SettingPage.lock],
      ),
      .photos => (
        '按时间或文件夹查看照片、截图和收藏夹。',
        [
          ('调整视图', '用滚轮或双指缩放，拖动查看细节。按 Ctrl+R 旋转视图，不改动原图。'),
          ('幻灯片放映', '按 F5 启动放映，按空格暂停或继续，按 Esc 返回。'),
          ('个性化', '从更多操作中选择“设为桌面背景”或“设为锁屏界面”。'),
        ],
        [SettingPage.background, SettingPage.captures, SettingPage.camera],
      ),
      .edge => (
        '这里是示例桌面的本地浏览器，用来查看内置帮助、搜索结果和虚拟文件。',
        [
          ('浏览', '按 Ctrl+L 选择地址栏。输入应用名、设置或文件名，按 Enter 搜索。'),
          ('标签页', '按 Ctrl+T 新建标签页，按 Ctrl+W 关闭，按 Ctrl+Shift+T 恢复最近关闭的页面。拖动标签页可调整顺序。'),
          ('收藏', '按 Ctrl+D 收藏或移除当前页面，按 Ctrl+Shift+O 打开收藏夹。'),
        ],
        [SettingPage.defaults, SettingPage.permissions],
      ),
      .terminal => (
        '命令提示符只访问示例的虚拟磁盘。',
        [('查看帮助', '输入 help 获取可用命令列表，输入 dir 查看当前目录。'), ('切换位置', '输入 cd 文档 进入文档目录。输入 cd .. 回到上一级。')],
        [SettingPage.about],
      ),
      .run => (
        '键入应用名或本地路径，即可在示例桌面中打开它。',
        [('常用命令', '试试 explorer、taskmgr、notepad 或 calc。'), ('系统设置', '输入 ms-settings:display 直接跳转到屏幕设置。')],
        [SettingPage.apps],
      ),
      .projects => ('在内置项目资料中浏览、筛选和查找文档。', [('导航', '选择文件夹或使用搜索框，右键单击可查看与当前项目有关的菜单。')], [SettingPage.themes]),
    };
    return _document('${app.title}使用指南', [
      Text(intro),
      const SizedBox(height: 18),
      Div(
        style: .new(alignment: .centerLeft, width: '100%'),
        child: WinButton(
          key: ValueKey('guide-launch-${app.name}'),
          primary: true,
          child: app == .edge
              ? '返回新标签页'
              : s.prefs.installed(app)
              ? '打开${app.title}'
              : '管理可选功能',
          onTap: (_) => app == .edge ? model.go(LocalBrowser.home) : s.launch(app),
        ),
      ),
      for (final (title, body) in tips) ...[_heading(title), Text(body)],
      _heading('相关设置'),
      for (final page in pages)
        Div(
          style: .new(alignment: .centerLeft, width: '100%'),
          child: _openSetting(page),
        ),
    ]);
  }

  Widget _settings(SettingPage page) {
    final path = [page.group.title, if (page.parent case final parent?) parent.title, page.title];
    final guidance = switch (page) {
      .display => '选择缩放级别和分辨率后，检查示例桌面的可用空间。新的显示模式需要确认，超时会自动还原。',
      .sound => '先选择输出设备，再拖动主音量或按扬声器图标切换静音。任务栏的音量面板也会同步。',
      .startup => '切换应用右侧的开关。下次重新启动示例桌面时，启用的应用会自动打开。',
      .start => '可以选择显示应用列表和常用应用。要调整磁贴，在开始菜单中右键应用或拖动磁贴。',
      .taskbar => '选择小任务栏按钮、自动隐藏或任务视图。要固定应用，请在任务栏上右键单击它。',
      .background => '从预览下方选择一张图片，也可以浏览“图片”或“捕获”文件夹里的照片和截图。',
      .colors => '选择浅色、深色或自定义模式，再从颜色网格中选择强调色。可分别控制开始菜单和标题栏着色。',
      .themes => '选择预设以同时更改桌面背景、强调色和窗口外观；Windows 7 预设会使用经典窗口与菜单。',
      .defaults => '给图像与文本文档选择默认程序。下次在文件资源管理器中双击对应文件会使用新程序。',
      .gamebar || .captures => '按 Ctrl+Shift+G 打开示例游戏栏，按 Ctrl+Shift+F12 保存活动窗口或整个模拟桌面的截图。',
      .clipboard => '用资源管理器复制文件，再查看文件剪贴板历史。清除不会改动电脑的系统剪贴板。',
      .wifi => '先关闭飞行模式，打开 WLAN，再从可用网络中选择要连接的网络。连接状态可在任务栏查看。',
      .camera || .location || .microphone => '先打开总开关，再检查列表中对应应用是否获准访问。允许后需回到应用主动测试，访问时间会出现在设置页下方。',
      .icons => '勾选要显示的系统图标。如果桌面上所有图标都不可见，请在桌面右键菜单中检查“查看”。',
      _ => _groupTip(page.group),
    };
    return _document(page.title, [
      Text('设置  ›  ${path.join('  ›  ')}', style: .new(color: muted)),
      const SizedBox(height: 20),
      Text(guidance),
      const SizedBox(height: 15),
      Div(
        style: .new(alignment: .centerLeft, width: '100%'),
        child: _openSetting(page),
      ),
      _heading('同一分类的帮助'),
      for (final next in page.group.pages.where((p) => p != page).take(5))
        _tile(next.name, WinIcon(next.icon), next.title, next.group.title, () => model.go(model.settings(next))),
      _tile('guide-settings', DeskApp.settings.icon(23), '设置使用指南', '浏览全部操作说明', () => model.go(model.app(.settings))),
    ]);
  }

  String _groupTip(SettingGroup group) => switch (group) {
    .system => '选择要调整的设备或系统行为。任务栏、示例窗口和操作中心会使用同一组偏好设置。',
    .devices => '先连接或配对示例设备，再选择对应的首选项。断开连接不会删除配对记录。',
    .phone => '选择移动平台，按照提示建立虚拟连接。取消关联只清除此桌面中的设备记录。',
    .internet => '从“状态”查看当前连接；飞行模式会关闭无线连接。流量和设备信息只属于此桌面。',
    .personal => '用页面上方的桌面预览检查外观。调整颜色和布局不会改变宿主系统。',
    .software => '在“应用和功能”中查找程序，关闭所有相关窗口后再卸载。移除的可选功能可以重新安装。',
    .user => '在本地帐户中更改名称或头像。打开开始菜单或锁屏界面，即可检查更改结果。',
    .time => '任务栏时钟和日历采用此处的地区与时间设置，虚拟时区不会改变电脑的系统时间。',
    .gaming => '游戏栏可显示当前窗口和性能数据。捕获的画面保存在虚拟磁盘，不会记录真实桌面。',
    .access => '调整文字、对比度或指针显示。如果调整后看不清，可以通过“屏幕”页面恢复显示设置。',
    .search => '选择搜索范围和要排除的文件夹。资源管理器中手动指定的查找位置不受索引选项限制。',
    .privacy => '可按应用控制访问权限。所有示例数据都来自此桌面，不会调用电脑上的传感器。',
    .maintenance => '检查本地演示更新或备份虚拟文档。重启前先保存工作，操作只影响示例桌面。',
  };
}
