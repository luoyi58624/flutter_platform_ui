import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 宽窗显示固定窗格，窄窗切到抽屉。页面、通知数和展开项属于单独的窗口实例。
class const NavigationSample({super.key}) extends StatefulWidget {
  @override
  State<NavigationSample> createState() => _Navigation();
}

class _Navigation extends State<NavigationSample> {
  int _page = 0;
  bool _mute = false;
  bool _expanded = false;
  int _count = 3;

  void _go(int v) => setState(() => _page = v);

  @override
  Widget build(BuildContext context) {
    final titles = ['主页', '通知', '帐户'];
    return Div(
      style: .new(height: 338, bgColor: .new(ThemeModeProvider.isDark(context) ? 0xff202020 : 0xffffffff)),
      child: WinNavigationView<int>(
        value: _page,
        onChanged: _go,
        paneWidth: 184,
        collapseAt: 506,
        items: [
          const .new(value: 0, title: '主页', icon: WinIcon(.home)),
          .new(
            value: 1,
            title: '通知',
            icon: const WinIcon(.bell),
            badge: WinBadge(count: _count, visible: _count > 0),
          ),
          const .new(value: 2, title: '帐户', icon: WinIcon(.person)),
        ],
        header: Padding(
          padding: const .symmetric(horizontal: 14, vertical: 9),
          child: Text(titles[_page], style: const .new(fontSize: 20, maxLines: 1, textOverflow: .ellipsis)),
        ),
        child: Scroll(
          key: ValueKey(_page),
          children: [
            Padding(
              padding: const .symmetric(horizontal: 10, vertical: 5),
              child: Column(
                crossAxisAlignment: .stretch,
                mainAxisSize: .min,
                spacing: 8,
                children: [
                  if (_page == 0) ...[
                    WinNavigationTile(
                      key: const ValueKey('goto-alerts'),
                      title: '通知',
                      description: '查看未读消息和通知设置',
                      icon: const WinIcon(.bell, size: 27),
                      onPressed: () => _go(1),
                    ),
                    WinNavigationTile(
                      title: '帐户',
                      description: '头像、名称和登录信息',
                      icon: const WinIcon(.person, size: 27),
                      onPressed: () => _go(2),
                    ),
                  ] else if (_page == 1) ...[
                    WinInfoBar(_count == 0 ? '没有未读通知。' : '你有 $_count 条未读通知。', severity: _count == 0 ? .success : .info),
                    DemoCommands([
                      WinButton(
                        key: const ValueKey('mark-read'),
                        disabled: _count == 0,
                        child: '全部已读',
                        onTap: (_) => setState(() => _count = 0),
                      ),
                      WinButton(child: '添加通知', onTap: (_) => setState(() => _count++)),
                    ]),
                    WinExpander(
                      title: '通知设置',
                      expanded: _expanded,
                      onChanged: (v) => setState(() => _expanded = v),
                      child: WinSwitch(label: '静音', value: _mute, onChanged: (v) => setState(() => _mute = v)),
                    ),
                  ] else ...[
                    const WinPersonPicture(name: '张晓明', size: 72),
                    const DemoLine('张晓明'),
                    const DemoLine('Windows · 本地帐户'),
                    WinListItem(title: '返回主页', leading: const WinIcon(.back), onTap: (_) => _go(0)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 展示单人缩写、分组和自定义照片与角标叠放，以及信息条通知的关闭与撤销。
class const PeopleSample({super.key}) extends StatefulWidget {
  @override
  State<PeopleSample> createState() => _People();
}

class _People extends State<PeopleSample> {
  static const _avatars = ['李小雨', 'Alex Lee', '设计小组'];
  static const _statuses = ['今天 09:48', '昨天 17:02', '星期三'];
  static const _info = <WinSeverity, String>{
    .info: '新邮件已送达。',
    .success: '所有邮件已同步。',
    .warning: '连接已中断，正在显示离线邮件。',
    .error: '未能同步邮件，请重试。',
  };
  final _counts = [4, 1, 105];
  int _current = 0;
  WinSeverity _severity = .info;
  bool _visible = true;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      for (var i = 0; i < _avatars.length; ++i)
        WinListItem(
          key: ValueKey('person-$i'),
          leading: WinBadge(
            count: _counts[i],
            visible: _counts[i] > 0,
            child: WinPersonPicture(name: _avatars[i], size: 44, group: i == 2),
          ),
          selected: i == _current,
          title: _avatars[i],
          subtitle: _statuses[i],
          onTap: (_) => setState(() {
            _current = i;
            _counts[i] = 0;
          }),
        ),
      const SizedBox(height: 12),
      DemoCommands([
        WinButton(
          child: '新邮件',
          onTap: (_) => setState(() {
            _counts[_current]++;
            _severity = .info;
            _visible = true;
          }),
        ),
        for (final type in WinSeverity.values)
          WinToggleButton(
            child: type.label,
            value: _visible && _severity == type,
            onChanged: (on) => setState(() {
              _severity = type;
              _visible = on;
            }),
          ),
      ]),
      if (_visible) const SizedBox(height: 11),
      if (_visible)
        WinInfoBar(
          _info[_severity]!,
          severity: _severity,
          onClose: () => setState(() => _visible = false),
          action: _severity != .error
              ? null
              : WinHyperlink('重试', onPressed: () => setState(() => _severity = .success)),
        ),
    ],
  );
}
