part of 'pages.dart';

extension _Account on _Page {
  Future<void> _name() async {
    final name = await ask(
      '更改帐户名称',
      '在开始菜单和任务管理器中显示的名称。不会重命名用户文件夹。',
      value: prefs.user,
      validate: (v) => v.characters.length > 32 ? '显示名称最多 32 个字符。' : null,
    );
    if (name != null && mounted) change(() => prefs.user = name);
  }

  List<Widget> account() => [
    block(AccountPortrait(picture: prefs.accountPicture, size: 154)),
    block(Text(prefs.user, style: const TextStyle(fontSize: 24, height: 1.2)), bottom: 8),
    note('本地帐户', bottom: 2),
    note('管理员', bottom: 12),
    link('更改帐户名称', _name),
    heading('创建你的头像'),
    block(
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          for (final picture in AccountPicture.values)
            WinCommandButton(
              key: ValueKey(picture),
              width: 68,
              height: 68,
              selected: prefs.accountPicture == picture,
              tooltip: switch (picture) {
                .silhouette => '默认头像',
                .letters => '姓名缩写',
                .dusk => '暮色山谷',
                .ocean => '海岸线',
              },
              onPressed: () => change(() => prefs.accountPicture = picture),
              child: AccountPortrait(picture: picture, size: 56),
            ),
        ],
      ),
    ),
    heading('帐户文件夹'),
    link(files.profile.path, () => session.openEntry(files.profile), icon: .folder),
    check('在桌面上显示用户的文件', prefs.showProfile, (v) => change(() => prefs.showProfile = v)),
    to(.signin),
  ];

  List<Widget> signin() => [
    heading('需要登录', first: true),
    select<bool>(
      '如果你离开了电脑，Windows 应在何时要求你重新登录？',
      prefs.lockAfterSleep,
      const {true: '当电脑从睡眠中唤醒时', false: '从不'},
      (v) => change(() => prefs.lockAfterSleep = v),
      id: 'signin-after-sleep',
    ),
    button('锁定', () {
      session.dismiss();
      session.screen.value = .locked;
    }, id: 'account-lock'),
    note('示例锁屏不使用密码，按任意键即可继续。不会读取或修改宿主帐户。', weak: true),
    heading('隐私'),
    toggle('在锁屏界面上显示日历提醒', prefs.lockAgenda, (on) => change(() => prefs.lockAgenda = on)),
    to(.lock),
    to(.power),
    heading('登录时启动应用'),
    note('已选择 ${prefs.startup.length} 个应用在模拟重启后自动打开。', weak: true),
    to(.startup, label: '管理启动应用'),
  ];
}
