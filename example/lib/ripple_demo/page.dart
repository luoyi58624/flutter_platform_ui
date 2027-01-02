import 'package:flutter/widgets.dart';

import 'ripple.dart';

/// 通用波纹演示页。
///
/// 这个页面只使用 Flutter 官方 widget；它由 example 现有 Navigator 打开，
/// 不使用 core_widgets / android_ui / material_ui。
class RippleDemoPage extends StatefulWidget {
  const RippleDemoPage({super.key});

  @override
  State<RippleDemoPage> createState() => _RippleDemoPageState();
}

class _RippleDemoPageState extends State<RippleDemoPage> {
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
    return ColoredBox(
      color: const Color(0xff0d1117),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Header(onBack: () => Navigator.of(context).maybePop()),
                  const SizedBox(height: 20),
                  const Text(
                    '一个只依赖 Flutter 官方 widget 的通用波纹。',
                    style: TextStyle(fontSize: 18, color: Color(0xff9aa4b2)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '不依赖 Material、material_ui、core_widgets 或 android_ui。波纹画在内容上方，不透明的 ColoredBox 也盖不住它。',
                    style: TextStyle(color: Color(0xff7d8590)),
                  ),
                  const SizedBox(height: 20),
                  _StatusBar(count: _count, last: _last),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _DemoCard(
                        title: '普通按钮',
                        description: 'onTap、圆角和 hover。',
                        child: _Button(label: '点击我', color: const Color(0xff4f7cff), onTap: () => _activate('普通按钮')),
                      ),
                      _DemoCard(
                        title: '不透明 ColoredBox',
                        description: '宿主内部直接放 ColoredBox，波纹仍然可见。',
                        child: Ripple(
                          onTap: () => _activate('ColoredBox'),
                          borderRadius: BorderRadius.circular(14),
                          child: const ColoredBox(
                            color: Color(0xff23324a),
                            child: SizedBox(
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
                        description: 'ShapeBorder 裁剪 + 触点扩散。',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Ripple(
                              onTap: () => _activate('圆形 +'),
                              shape: const CircleBorder(),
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
                            Ripple(
                              onTap: () => _activate('圆形 ×'),
                              shape: const CircleBorder(),
                              color: const Color(0xfffda4af),
                              opacity: 0.4,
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
                      _DemoCard(
                        title: '键盘',
                        description: 'Tab 聚焦，Enter / Space 从中心触发。',
                        child: Ripple(
                          autofocus: true,
                          onTap: () => _activate('键盘'),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xff1f2937),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xff374151)),
                            ),
                            child: const Text('聚焦后按 Enter', style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                      _DemoCard(
                        title: '多指',
                        description: '多根手指同时按下，各自扩散、各自取消。',
                        child: Ripple(
                          color: const Color(0xfffbbf24),
                          opacity: 0.35,
                          hoverOpacity: 0.08,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            height: 96,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xff2a2112),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xff5b431d)),
                            ),
                            child: const Text(
                              '用两根手指同时按住',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xfffde68a)),
                            ),
                          ),
                        ),
                      ),
                      _DemoCard(
                        title: '自定义颜色/强度',
                        description: 'color、hoverColor、opacity 都可以调。',
                        child: Ripple(
                          onTap: () => _activate('自定义'),
                          color: const Color(0xffff8a65),
                          hoverColor: const Color(0xffffd180),
                          opacity: 0.4,
                          hoverOpacity: 0.1,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xff3a1d16),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xff7c3a24)),
                            ),
                            child: const Text('橙色波纹', style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                      _DemoCard(
                        title: '禁用',
                        description: 'enabled: false 时没有波纹、hover、焦点或点击。',
                        child: Ripple(
                          enabled: false,
                          onTap: () => _activate('不应该发生'),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xff161b22),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xff30363d)),
                            ),
                            child: const Text('禁用', style: TextStyle(color: Color(0xff6e7681))),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    '提示：点击、长按、拖动、Tab / Enter / Space 都可以试。',
                    style: TextStyle(color: Color(0xff7d8590), fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Ripple(
          onTap: onBack,
          color: const Color(0xff9aa4b2),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xff161b22),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xff30363d)),
            ),
            child: const Text('← 返回', style: TextStyle(fontSize: 13, color: Color(0xff9aa4b2))),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Ripple',
            style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -1),
          ),
        ),
      ],
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.count, required this.last});

  final int count;
  final String last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xff161b22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xff30363d)),
      ),
      child: Row(
        children: [
          Text('激活 $count 次', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              last,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xff8b949e)),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.title, required this.description, required this.child});

  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff161b22),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xff30363d)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(description, style: const TextStyle(fontSize: 12, color: Color(0xff8b949e), height: 1.35)),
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
    return Ripple(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
        child: Text(
          label,
          style: const TextStyle(color: Color(0xffffffff), fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
