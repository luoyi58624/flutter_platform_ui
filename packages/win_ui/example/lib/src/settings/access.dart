part of 'pages.dart';

extension _Access on _Page {
  List<Widget> text() {
    final saved = (prefs.textScale * 100).round();
    final value = draft ?? saved;
    return [
      heading('放大文本', first: true),
      note('调整滑块以更改示例文本的大小，然后选择“应用”。'),
      block(
        Div(
          style: .new(
            width: '100%',
            minHeight: 92,
            padding: const .all(16),
            alignment: AlignmentDirectional.centerStart,
            border: .all(borderColor: edge),
          ),
          child: Text(
            '示例文本  Windows  $value%',
            style: .new(fontSize: 16, textOptions: .new(textScaler: TextScaler.linear(value / 100))),
          ),
        ),
      ),
      slider(
        '',
        value,
        (v) => local(() => draft = v.round()),
        min: 100,
        max: 200,
        step: 5,
        width: 420,
        id: 'text-scale',
      ),
      button(
        '应用',
        saved == value
            ? null
            : () {
                change(() => prefs.textScale = value / 100);
                local(() => draft = null);
              },
        id: 'apply-text',
      ),
      heading('放大所有内容'),
      note('当前显示缩放：${(prefs.display.scale * 100).round()}%', weak: true),
      to(.display, label: '在其他显示器上更改应用和文本的大小'),
      to(.magnifier, label: '使用放大镜'),
      heading('简化和个性化 Windows'),
      toggle('在 Windows 中显示动画', prefs.animations, (v) => change(() => prefs.animations = v), id: 'animations'),
      toggle(
        '在 Windows 中显示透明度',
        prefs.transparency,
        prefs.highContrast ? null : (v) => change(() => prefs.transparency = v),
      ),
      toggle(
        '显示桌面背景图像',
        prefs.showWallpaper && !prefs.highContrast,
        prefs.highContrast ? null : (v) => change(() => prefs.showWallpaper = v),
        id: 'show-wallpaper',
      ),
      to(.background),
      to(.contrast),
    ];
  }

  List<Widget> cursor() => [
    heading('更改文本光标外观', first: true),
    note('单击下面的文字，在示例中查看光标。'),
    block(
      Input(
        key: const ValueKey('caret-preview'),
        value: _caretPreview,
        onChanged: (text) => local(() => _caretPreview = text),
      ),
    ),
    slider(
      '更改文本光标粗细',
      prefs.caretWidth,
      (v) => change(() => prefs.caretWidth = v.round()),
      min: 1,
      max: 12,
      id: 'caret-width',
    ),
    heading('选择光标颜色'),
    if (prefs.highContrast) ...[
      note('正在使用高对比度颜色。'),
      to(.contrast),
    ] else ...[
      block(
        WinColorPalette(
          key: const ValueKey('caret-colors'),
          value: prefs.caretColor,
          onChanged: (v) => change(() => prefs.caretColor = v),
          colors: const [
            Color(0xff0078d4),
            Color(0xffdf1732),
            Color(0xffe86204),
            Color(0xff1a8f4f),
            Color(0xff7038a7),
            Color(0xffe3008c),
            Color(0xff111111),
            Color(0xffffffff),
          ],
        ),
      ),
      link('选择自定义光标颜色', () async {
        final value = await WinColorPicker.show(context, initial: prefs.caretColor, title: '选择光标颜色');
        if (mounted && value != null) change(() => prefs.caretColor = value);
      }, icon: .add),
    ],
    button(
      '恢复默认值',
      () => change(() {
        prefs.caretWidth = 1;
        prefs.caretColor = const Color(0xff0078d4);
      }),
    ),
    heading('使指针更易于查看'),
    toggle('显示虚拟指针定位圈', prefs.largerCursor, (on) => change(() => prefs.largerCursor = on), id: 'pointer-ring'),
    to(.mouse),
  ];

  List<Widget> magnifier() => [
    heading('使用放大镜', first: true),
    toggle('打开放大镜', prefs.magnifier, (v) => change(() => prefs.magnifier = v), id: 'magnifier'),
    note('移动指针以查看放大的桌面。放大镜不拦截鼠标点击、滚动和拖动。', weak: true),
    heading('更改缩放级别'),
    block(
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          button(
            '−',
            prefs.magnification > 100 ? () => change(() => prefs.magnification -= 25) : null,
            bottom: 0,
            id: 'zoom-minus',
          ),
          Text('${prefs.magnification}%', style: .new(fontSize: 18)),
          button(
            '+',
            prefs.magnification < 400 ? () => change(() => prefs.magnification += 25) : null,
            bottom: 0,
            id: 'zoom-plus',
          ),
        ],
      ),
    ),
    slider(
      '',
      prefs.magnification,
      (v) => change(() => prefs.magnification = v.round()),
      min: 100,
      max: 400,
      step: 25,
      id: 'magnification',
    ),
    note('快捷键', emphasis: true),
    info({'放大': 'Windows 键 + 加号', '缩小': 'Windows 键 + 减号', '关闭': 'Windows 键 + Esc'}),
    note('系统可能会优先处理这些组合键，建议用上面的控件调整示例。', weak: true),
    to(.cursor),
  ];

  List<Widget> contrast() {
    final black = prefs.contrastDark;
    final paper = Color(black ? 0xff000000 : 0xffffffff);
    final ink = Color(black ? 0xffffffff : 0xff000000);
    final selection = Color(black ? 0xff1aebff : 0xff003399);
    return [
      toggle('打开高对比度', prefs.highContrast, (v) => change(() => prefs.highContrast = v), id: 'contrast'),
      note('使用对比度较高的颜色，使文本和应用更易于查看。关闭后还原原来的主题和桌面背景。'),
      select<bool>(
        '选择主题',
        black,
        const {true: '高对比度黑色', false: '高对比度白色'},
        (v) => change(() => prefs.contrastDark = v),
        id: 'contrast-theme',
      ),
      block(
        Div(
          style: .new(bgColor: paper, width: '100%', padding: const .all(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('文本', style: .new(color: ink)),
              const SizedBox(height: 14),
              Text(
                '超链接',
                style: .new(
                  color: selection,
                  textDecorationLine: TextDecoration.underline,
                  textDecorationColor: selection,
                ),
              ),
              const SizedBox(height: 14),
              Div(
                style: .new(bgColor: selection),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('选定的文本', style: .new(color: paper)),
                ),
              ),
              const SizedBox(height: 14),
              Div(
                style: .new(
                  padding: const .symmetric(horizontal: 14, vertical: 5),
                  border: .all(borderColor: ink),
                ),
                child: Text('按钮文字', style: .new(color: ink)),
              ),
            ],
          ),
        ),
      ),
      to(.colors),
      to(.text, label: '更改文本大小'),
    ];
  }

  List<Widget> narrator() => [
    heading('使用讲述人', first: true),
    note('辅助阅读会跟随当前键盘焦点，显示控件名称和角色。语音由系统中已有的读屏工具提供，不会替你启动系统讲述人。'),
    toggle('启用辅助阅读', prefs.narrator, (v) => change(() => prefs.narrator = v), id: 'reader'),
    heading('选择要使用的反馈'),
    check(
      '在屏幕上显示焦点提示',
      prefs.showFocusLabel,
      prefs.announceFocus ? (v) => change(() => prefs.showFocusLabel = v) : null,
      id: 'focus-label',
    ),
    check(
      '向读屏工具发送焦点变化',
      prefs.announceFocus,
      prefs.showFocusLabel ? (v) => change(() => prefs.announceFocus = v) : null,
      id: 'focus-live',
    ),
    heading('试一试'),
    note('按 Tab 和 Shift + Tab 在控件间移动。这里只报告控件名称，不显示你输入的内容。', weak: true),
    block(const Input(key: ValueKey('test-reader-input'), placeholder: '示例输入')),
    button('示例按钮', () => message('示例', '已按下示例按钮。')),
    to(.cursor),
    to(.contrast),
  ];
}
