import 'package:flutter/widgets.dart';

import 'm2_adapter.dart';
import 'ripple.dart';

/// 通用波纹演示页。
///
/// 页面主体只使用 Flutter 官方 widget；M2 对比模式通过 [M2Ripple] 调用
/// android_ui 的真实 M2 波纹，通用模式不依赖当前库。
class RippleDemoPage extends StatefulWidget {
  const RippleDemoPage({super.key});

  @override
  State<RippleDemoPage> createState() => _RippleDemoPageState();
}

class _RippleDemoPageState extends State<RippleDemoPage> {
  bool _dark = true;
  bool _m2 = false;
  int _count = 0;
  String _last = '还没有操作';

  void _activate(String label) {
    setState(() {
      _count++;
      _last = label;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = _dark ? _DemoPalette.dark : _DemoPalette.light;
    return _RippleMode(
      m2: _m2,
      child: DefaultTextStyle(
        style: TextStyle(color: palette.text, fontSize: 15, height: 1.45),
        child: ColoredBox(
          key: const ValueKey('ripple-demo-background'),
          color: palette.background,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Header(
                        dark: _dark,
                        m2: _m2,
                        palette: palette,
                        onToggleTheme: () => setState(() => _dark = !_dark),
                        onToggleM2: () => setState(() => _m2 = !_m2),
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(height: 20),
                      Text('一个只依赖 Flutter 官方 widget 的通用波纹。', style: TextStyle(fontSize: 18, color: palette.muted)),
                      const SizedBox(height: 6),
                      Text(
                        _m2
                            ? '当前使用 android_ui 的真实 M2 波纹（对比模式）。'
                            : '通用 Ripple：支持控制器和 LayerLink 跟随；颜色读 DefaultTextStyle，形状交给 ClipRRect。',
                        style: TextStyle(color: palette.subtle),
                      ),
                      const SizedBox(height: 20),
                      _StatusBar(count: _count, last: _last, palette: palette),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          _DemoCard(
                            title: '普通按钮',
                            description: '波纹颜色来自 DefaultTextStyle，圆角来自 ClipRRect。',
                            palette: palette,
                            child: _Button(label: '点击我', color: palette.accent, onTap: () => _activate('普通按钮')),
                          ),
                          _DemoCard(
                            title: '不透明 ColoredBox',
                            description: '宿主内部直接放 ColoredBox，波纹仍然可见。',
                            palette: palette,
                            child: _Rippled(
                              color: palette.coloredBoxText,
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _activate('ColoredBox'),
                              child: ColoredBox(
                                color: palette.coloredBox,
                                child: const SizedBox(
                                  height: 56,
                                  child: Center(
                                    child: Text('ColoredBox 上的波纹', style: TextStyle(fontWeight: FontWeight.w600)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          _DemoCard(
                            title: '圆形',
                            description: 'ClipRRect 负责圆角，波纹本身不接收 radius/shape 参数。',
                            palette: palette,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _Rippled(
                                  color: const Color(0xffffffff),
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => _activate('圆形 +'),
                                  child: Container(
                                    width: 56,
                                    height: 56,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(colors: [Color(0xff5eead4), Color(0xff22d3ee)]),
                                    ),
                                    child: const Center(
                                      child: Text(
                                        '+',
                                        style: TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.w300,
                                          color: Color(0xff062f2b),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _Rippled(
                                  color: const Color(0xfffda4af),
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => _activate('圆形 ×'),
                                  child: Container(
                                    width: 56,
                                    height: 56,
                                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xff3b1d2a)),
                                    child: const Center(
                                      child: Text('×', style: TextStyle(fontSize: 24, color: Color(0xfffecdd3))),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!_m2)
                            _DemoCard(
                              title: '控制器 + 跟随',
                              description: '外部 RippleController 驱动，LayerLink 跟随滑块。',
                              palette: palette,
                              child: _FollowDemo(palette: palette),
                            ),
                          _DemoCard(
                            title: '样式颜色',
                            description: '改 DefaultTextStyle 的颜色即可改变波纹颜色。',
                            palette: palette,
                            child: _Rippled(
                              color: const Color(0xffff8a65),
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _activate('样式颜色'),
                              child: Container(
                                height: 56,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: palette.surfaceAlt,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xffff8a65).withValues(alpha: 0.7)),
                                ),
                                child: Text(
                                  '橙色波纹',
                                  style: TextStyle(fontWeight: FontWeight.w600, color: palette.text),
                                ),
                              ),
                            ),
                          ),
                          _DemoCard(
                            title: '禁用',
                            description: 'enabled: false 时没有波纹和点击。',
                            palette: palette,
                            child: _Rippled(
                              color: palette.muted,
                              borderRadius: BorderRadius.circular(14),
                              enabled: false,
                              onTap: () => _activate('不应该发生'),
                              child: Container(
                                height: 56,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: palette.surfaceAlt,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: palette.border),
                                ),
                                child: Text('禁用', style: TextStyle(color: palette.muted)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text('提示：点击按钮、拖动滑块都可以试。', style: TextStyle(color: palette.subtle, fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RippleMode extends InheritedWidget {
  const _RippleMode({required this.m2, required super.child});

  final bool m2;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_RippleMode>()?.m2 ?? false;

  @override
  bool updateShouldNotify(_RippleMode oldWidget) => m2 != oldWidget.m2;
}

/// 演示页自己的样式包装：用官方 `DefaultTextStyle` 提供波纹颜色，
/// 用官方 `ClipRRect` 提供形状裁剪，再交给 [Ripple]。
///
/// 它不是波纹 API 的一部分；[Ripple] 本身不接收这些视觉参数。
class _Rippled extends StatelessWidget {
  const _Rippled({
    required this.color,
    required this.borderRadius,
    required this.child,
    this.onTap,
    this.enabled = true,
  });

  final Color color;
  final BorderRadius borderRadius;
  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final content = DefaultTextStyle(
      style: DefaultTextStyle.of(context).style.copyWith(color: color),
      child: ClipRRect(borderRadius: borderRadius, child: child),
    );
    if (_RippleMode.of(context)) {
      return M2Ripple(color: color, borderRadius: borderRadius, onTap: onTap, enabled: enabled, child: content);
    }
    return Ripple(onTap: onTap, enabled: enabled, child: content);
  }
}

class _FollowDemo extends StatefulWidget {
  const _FollowDemo({required this.palette});

  final _DemoPalette palette;

  @override
  State<_FollowDemo> createState() => _FollowDemoState();
}

class _FollowDemoState extends State<_FollowDemo> {
  final LayerLink _link = LayerLink();
  final RippleController _controller = RippleController();
  double _value = 0.5;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setValue(double x, double max) {
    if (max <= 0) return;
    setState(() => _value = (x / max).clamp(0.0, 1.0).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        const thumb = 24.0;
        final maxX = constraints.maxWidth - thumb;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            _setValue(event.localPosition.dx - thumb / 2, maxX);
            _controller.down(event.localPosition);
          },
          onPointerMove: (event) => _setValue(event.localPosition.dx - thumb / 2, maxX),
          onPointerUp: (_) => _controller.up(),
          onPointerCancel: (_) => _controller.cancel(),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(color: palette.surfaceAlt, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
                Positioned(
                  left: _value * maxX,
                  child: CompositedTransformTarget(
                    link: _link,
                    child: Container(
                      width: thumb,
                      height: thumb,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.accent,
                        border: Border.all(color: palette.surface, width: 2),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DefaultTextStyle(
                      style: DefaultTextStyle.of(context).style.copyWith(color: palette.accent),
                      child: Ripple(follow: _link, controller: _controller, child: const SizedBox.expand()),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DemoPalette {
  const _DemoPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.muted,
    required this.subtle,
    required this.accent,
    required this.switchTrack,
    required this.switchThumb,
    required this.coloredBox,
    required this.coloredBoxText,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color muted;
  final Color subtle;
  final Color accent;
  final Color switchTrack;
  final Color switchThumb;
  final Color coloredBox;
  final Color coloredBoxText;

  static const dark = _DemoPalette(
    background: Color(0xff0d1117),
    surface: Color(0xff161b22),
    surfaceAlt: Color(0xff1f2937),
    border: Color(0xff30363d),
    text: Color(0xffe6edf3),
    muted: Color(0xff9aa4b2),
    subtle: Color(0xff7d8590),
    accent: Color(0xff4f7cff),
    switchTrack: Color(0xff30363d),
    switchThumb: Color(0xffe6edf3),
    coloredBox: Color(0xff23324a),
    coloredBoxText: Color(0xffe6edf3),
  );

  static const light = _DemoPalette(
    background: Color(0xfff4f6fb),
    surface: Color(0xffffffff),
    surfaceAlt: Color(0xffeef2f8),
    border: Color(0xffd8dee9),
    text: Color(0xff111827),
    muted: Color(0xff4b5563),
    subtle: Color(0xff6b7280),
    accent: Color(0xff2563eb),
    switchTrack: Color(0xffcbd5e1),
    switchThumb: Color(0xff2563eb),
    coloredBox: Color(0xffdbeafe),
    coloredBoxText: Color(0xff1e3a8a),
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.dark,
    required this.m2,
    required this.palette,
    required this.onToggleTheme,
    required this.onToggleM2,
    required this.onBack,
  });

  final bool dark;
  final bool m2;
  final _DemoPalette palette;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleM2;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Rippled(
              color: palette.muted,
              borderRadius: BorderRadius.circular(10),
              onTap: onBack,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.border),
                ),
                child: const Text('← 返回', style: TextStyle(fontSize: 13)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  _Toggle(
                    value: dark,
                    label: dark ? '深色' : '浅色',
                    semanticsLabel: '切换背景',
                    switchKey: const ValueKey('ripple-theme-switch'),
                    palette: palette,
                    onChanged: (_) => onToggleTheme(),
                  ),
                  _Toggle(
                    value: m2,
                    label: m2 ? 'M2' : '通用',
                    semanticsLabel: '切换波纹实现',
                    switchKey: const ValueKey('ripple-mode-switch'),
                    palette: palette,
                    onChanged: (_) => onToggleM2(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Ripple',
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w700,
            height: 1.1,
            letterSpacing: -1,
            color: palette.text,
          ),
        ),
      ],
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.value,
    required this.label,
    required this.semanticsLabel,
    required this.switchKey,
    required this.palette,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final String semanticsLabel;
  final Key switchKey;
  final _DemoPalette palette;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      toggled: value,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: palette.muted)),
          const SizedBox(width: 8),
          _Rippled(
            color: palette.switchThumb,
            borderRadius: BorderRadius.circular(999),
            onTap: () => onChanged(!value),
            child: AnimatedContainer(
              key: switchKey,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              width: 48,
              height: 28,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: palette.switchTrack, borderRadius: BorderRadius.circular(999)),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: palette.switchThumb),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.count, required this.last, required this.palette});

  final int count;
  final String last;
  final _DemoPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Text(
            '激活 $count 次',
            style: TextStyle(color: palette.text, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              last,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.title, required this.description, required this.child, required this.palette});

  final String title;
  final String description;
  final Widget child;
  final _DemoPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.text),
              ),
              const SizedBox(height: 4),
              Text(description, style: TextStyle(fontSize: 12, color: palette.muted, height: 1.35)),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Rippled(
      color: const Color(0xffffffff),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}
