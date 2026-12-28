part of 'window.dart';

class const _Frame({
  required final WinWindow window,
  required final bool floating,
  required final GlobalKey<PopupState> menu,
  required final VoidCallback openMenu,
  required final Widget Function(Widget child) grip,
}) extends StatelessWidget {
  List<MenuItem> _commands() => [
    if (window.titleBar.showMinMax) ...[
      MenuItem(title: '还原(R)', disabled: window.mode == .normal, onPressed: window.restore),
      MenuItem(title: '最小化(N)', onPressed: window.minimize),
      MenuItem(title: '最大化(X)', disabled: !window.resizable || window.maximized, onPressed: window.maximize),
      const MenuItem.divider(),
    ],
    MenuItem(title: '关闭(C)', shortcut: const Shortcut(LogicalKeyboardKey.f4, alt: true), onPressed: window.close),
  ];

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final bar = window.titleBar;
    final line = skin.lineExtent(context);
    final barHeight = skin.classic ? math.max(1, (bar.height / line + 1e-10).round()) * line : bar.height;
    final aero = skin.aero && floating;
    final accent = WinComponents.of(context).accentTitleBar && window.active;
    final border = window.active
        ? accent
              ? skin.accent
              : Color(skin.dark ? 0xff676767 : 0xff6f6f6f)
        : Color(skin.dark ? 0xff424242 : 0xffb6b6b6);
    final ink = !window.active
        ? Color(skin.dark ? 0xffa2a2a2 : 0xff777777)
        : accent
        ? skin.onAccent
        : skin.ink;
    final paper = skin.dark ? const Color(0xff202020) : skin.paper;
    final radius = BorderRadius.circular(aero ? 6 : 0);
    return _PreviewBoundary(
      key: window._previewKey,
      child: Div(
        style: .new(
          bgColor: paper,
          borderRadius: radius,
          border: floating ? .all(borderColor: border, borderWidth: line) : null,
          boxShadow: !floating
              ? null
              : [
                  // 经典窗框的投影紧贴边缘，右下略重。拖动与停下时使用同一层，不切换阴影。
                  if (skin.classic)
                    core.BoxShadow(
                      color: .new(window.active ? 0x54000000 : 0x29000000),
                      blurRadius: 8,
                      offset: const .new(1.25, 2),
                    )
                  else
                    core.BoxShadow(
                      color: .new(window.active ? 0x46000000 : 0x25000000),
                      blurRadius: window.active ? 26 : 14,
                      offset: const .new(0, 7),
                    ),
                ],
        ),
        child: Padding(
          padding: .all(floating ? line : 0),
          child: Div(
            style: .new(clipBehavior: aero ? .antiAlias : .hardEdge, borderRadius: .circular(aero ? 5 : 0)),
            child: Column(
              children: [
                Div(
                  style: .new(
                    bgColor: accent
                        ? skin.accent
                        : skin.dark
                        ? const Color(0xff191919)
                        : paper,
                    gradient: !aero || accent
                        ? null
                        : core.LinearGradient(
                            angle: 180,
                            colors: skin.dark
                                ? const [Color(0xff506478), Color(0xff2d3a46)]
                                : window.active
                                ? const [Color(0xffe2f3ff), Color(0xffb4d8f4)]
                                : const [Color(0xfff3f6f8), Color(0xffd5e1eb)],
                          ),
                  ),
                  child: WinContextMenu(
                    popupKey: menu,
                    getItems: _commands,
                    child: SizedBox(
                      height: barHeight,
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final width = math.min(bar.buttonWidth, box.maxWidth / 4);
                          final icon = bar.showIcon && window.icon != null && box.maxWidth > 185;
                          final caption = window.caption != null && box.maxWidth >= (bar.showIcon ? 440 : 200);
                          final row = Row(
                            children: [
                              if (icon)
                                WinCommandButton(
                                  width: 30,
                                  height: barHeight,
                                  semanticLabel: '窗口菜单',
                                  onPressed: openMenu,
                                  child: SizedBox.square(dimension: 16, child: window.icon),
                                ),
                              if (caption)
                                Div(
                                  style: .new(
                                    maxWidth: box.maxWidth - (bar.showMinMax ? 3 : 1) * width - (icon ? 30 : 0) - 50,
                                  ),
                                  child: window.caption!,
                                ),
                              Expanded(
                                child: grip(
                                  Padding(
                                    padding: EdgeInsets.only(left: icon ? 1 : 14, right: 6),
                                    child: !bar.showTitle && caption
                                        ? Div(
                                            semantics: .new(label: window.title),
                                            child: const SizedBox.expand(),
                                          )
                                        : Div(
                                            style: .new(alignment: .centerLeft),
                                            child: Text(
                                              window.title,
                                              style: .new(
                                                color: ink,
                                                fontSize: 12,
                                                fontWeight: .normal,
                                                maxLines: 1,
                                                textOverflow: .ellipsis,
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                              if (bar.showMinMax) ...[
                                _button(_Caption.minimize, window.minimize, ink, width, barHeight, aero),
                                _button(
                                  floating ? _Caption.maximize : _Caption.restore,
                                  !window.resizable
                                      ? null
                                      : floating
                                      ? window.maximize
                                      : window.restore,
                                  ink,
                                  width,
                                  barHeight,
                                  aero,
                                ),
                              ],
                              _button(_Caption.close, window.close, ink, width, barHeight, aero),
                            ],
                          );
                          if (accent || bar.background == null) return row;
                          return core.Stack(
                            fit: StackFit.expand,
                            children: [
                              Div(
                                style: .new(pointerEvents: .ignore),
                                child: bar.background,
                              ),
                              row,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Div(
                    style: .new(bgColor: paper),
                    child: SizedBox.expand(
                      child: LayoutBuilder(
                        builder: (context, box) => MediaQuery(
                          data: MediaQuery.of(context)
                              .copyWith(size: box.biggest, padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero),
                          child: RepaintBoundary(child: window.child),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _button(_Caption type, VoidCallback? onPressed, Color ink, double width, double height, bool aero) {
    final close = type == _Caption.close;
    final light = ink.computeLuminance() > .45;
    const white = Color(0xffffffff);
    return WinCommandButton(
      tooltip: type.label,
      width: aero && !close ? width * .68 : width,
      height: height,
      onPressed: onPressed,
      style: core.Style(
        bgColor: aero && close ? const Color(0xffc34631) : null,
        color: aero && close ? white : ink,
        onHover: core.Style(
          bgColor: close ? const Color(0xffe81123) : Color(light ? 0x25ffffff : 0x18000000),
          color: close ? white : ink,
        ),
        onTap: core.Style(
          bgColor: close ? const Color(0xffc50f1f) : Color(light ? 0x40ffffff : 0x33000000),
          color: close ? white : ink,
        ),
      ),
      child: Builder(
        builder: (context) => CustomPaint(
          size: const Size.square(12),
          painter: _CaptionPainter(type, Div.of(context).textStyle.color ?? ink),
        ),
      ),
    );
  }
}

enum _Caption {
  minimize('最小化'),
  maximize('最大化'),
  restore('还原'),
  close('关闭');

  const _Caption(this.label);
  final String label;
}

/// 按 10×10 逻辑像素绘制系统标题按钮，避免依赖宿主是否安装 Segoe 图标字体。
class _CaptionPainter extends CustomPainter {
  const _CaptionPainter(this.type, this.color);
  final _Caption type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    switch (type) {
      case .minimize:
        canvas.drawLine(const Offset(1, 6.5), const Offset(11, 6.5), p);
      case .maximize:
        canvas.drawRect(const Rect.fromLTRB(1.5, 1.5, 10.5, 10.5), p);
      case .restore:
        canvas.drawRect(const Rect.fromLTRB(1.5, 3.5, 8.5, 10.5), p);
        canvas.drawPath(
          Path()
            ..moveTo(3.5, 3.5)
            ..lineTo(3.5, 1.5)
            ..lineTo(10.5, 1.5)
            ..lineTo(10.5, 8.5)
            ..lineTo(8.5, 8.5),
          p,
        );
      case .close:
        canvas.drawLine(const Offset(1, 1), const Offset(11, 11), p);
        canvas.drawLine(const Offset(11, 1), const Offset(1, 11), p);
    }
  }

  @override
  bool shouldRepaint(_CaptionPainter oldDelegate) => type != oldDelegate.type || color != oldDelegate.color;
}
