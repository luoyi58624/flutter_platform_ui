import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 大肥鱼 UI：一套以 [Div] 为视觉底座、复用 core_widgets 交互组件的暖色基础组件示例。
///
/// 视觉层由页面用 [Style] 声明；按钮、输入、开关、复选框、滑块、标签、徽章、进度与浮层
/// 复用 core_widgets 的组件，外观通过 Style 和 builder 交回页面。这样既能看到样式能力，
/// 也能直接上手操作。
class DafeiyuUiPage extends StatefulWidget {
  const DafeiyuUiPage({super.key});

  @override
  State<DafeiyuUiPage> createState() => _DafeiyuUiPageState();
}

class _DafeiyuUiPageState extends State<DafeiyuUiPage> {
  int _clicks = 0;
  bool _notify = true;
  bool _softMotion = true;
  bool _remember = true;
  final _name = ValueNotifier<String>('');
  final _sweetness = ValueNotifier<double>(72);

  @override
  void dispose() {
    _name.dispose();
    _sweetness.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExamplePage(
      title: '大肥鱼 UI',
      trailing: const _Pill(label: 'v0.1 · 预览'),
      child: Div(
        style: const Style(
          bgColor: _Palette.cream,
          padding: EdgeInsets.symmetric(horizontal: 20),
          sm: Style(padding: EdgeInsets.symmetric(horizontal: 14)),
        ),
        child: Scroll(
          children: [
            Div(
              style: const .new(width: '100%', alignment: .topCenter),
              child: Div(
                style: const .new(width: '100%', maxWidth: 1040, padding: .only(top: 24, bottom: 52)),
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: 36,
                  children: [
                    _HeroCard(onDialog: _openDialog, onToast: _showToast),
                    const _Section(
                      eyebrow: 'DESIGN TOKENS',
                      title: '先定一套温柔的语气',
                      description: '暖白打底，珊瑚色点睛，墨色负责把话说清楚。圆角、留白和细边框，是这套 UI 的三件小外套。',
                      child: _TokensPanel(),
                    ),
                    _Section(
                      eyebrow: 'BUTTON',
                      title: '按钮，是页面的语气',
                      description: '主按钮负责把事说清楚，次按钮和文字按钮负责轻轻补充。悬停、按压、禁用都有回应。',
                      child: _ButtonsPanel(
                        clicks: _clicks,
                        onTap: () => setState(() => _clicks++),
                        onReset: () => setState(() => _clicks = 0),
                      ),
                    ),
                    _Section(
                      eyebrow: 'FORM',
                      title: '输入与选择，都应该轻轻松松',
                      description: '输入框用一条细线回应焦点，开关和滑块把状态画成看得见的动作。',
                      child: _FormsPanel(
                        name: _name,
                        sweetness: _sweetness,
                        notify: _notify,
                        softMotion: _softMotion,
                        remember: _remember,
                        onNotify: (value) => setState(() => _notify = value),
                        onSoftMotion: (value) => setState(() => _softMotion = value),
                        onRemember: (value) => setState(() => _remember = value),
                      ),
                    ),
                    const _Section(
                      eyebrow: 'FEEDBACK',
                      title: '反馈，是组件的小情绪',
                      description: '标签负责分类，徽章负责提醒，进度负责告诉你：已经走了多远。',
                      child: _FeedbackPanel(),
                    ),
                    const _Footer(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 打开一只会打招呼的小鱼。
  Future<void> _openDialog() => Dialog.show<void>(
    context,
    builder: (dialogContext) => Div(
      style: const Style(
        width: 360,
        padding: EdgeInsets.all(28),
        bgColor: _Palette.surface,
        borderRadius: BorderRadius.all(Radius.circular(28)),
        boxShadow: [BoxShadow(color: Color(0x33201f1c), blurRadius: 40, offset: Offset(0, 18))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 14,
        children: [
          const Div(
            style: Style(
              width: 78,
              height: 78,
              alignment: Alignment.center,
              bgColor: _Palette.soft,
              borderRadius: BorderRadius.all(Radius.circular(39)),
              iconSize: 52,
              iconColor: _Palette.coral,
            ),
            child: Icon.svg(_Icons.fishLogo),
          ),
          const Div(
            style: Style(fontSize: 20, fontWeight: FontWeight.w700, color: _Palette.ink),
            child: '嗨，主人～',
          ),
          const Div(
            style: Style(fontSize: 14, color: _Palette.muted, textAlign: TextAlign.center, lineHeight: 1.75),
            child: '大肥鱼 UI 的第一版已经做好啦。按钮、输入、开关和浮层，都是 Div 一点点拼出来的。',
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Button(
                  style: _dialogGhost,
                  onTap: (_) => Navigator.of(dialogContext).pop(),
                  child: const Div(child: '再逛逛'),
                ),
              ),
              Expanded(
                child: Button(
                  style: _dialogPrimary,
                  onTap: (_) => Navigator.of(dialogContext).pop(),
                  child: const Div(child: '收到啦'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  /// 在页面顶部飘一条轻提示。
  void _showToast() {
    Notice.show(
      context,
      duration: const Duration(milliseconds: 2200),
      builder: (context, _) => SafeArea(
        child: Column(
          children: [
            Div(
              style: const Style(
                margin: EdgeInsets.only(top: 18),
                padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                bgColor: _Palette.ink,
                color: Color(0xffffffff),
                fontSize: 13,
                fontWeight: FontWeight.w500,
                borderRadius: BorderRadius.all(Radius.circular(999)),
                boxShadow: [BoxShadow(color: Color(0x3320242e), blurRadius: 24, offset: Offset(0, 10))],
                iconSize: 16,
                iconColor: Color(0xffffc7ba),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: const [
                  Icon.svg(_Icons.sparkle),
                  Div(child: '大肥鱼收到你的招呼啦～'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _dialogPrimary = Style(
    height: 44,
    padding: EdgeInsets.symmetric(horizontal: 16),
    bgColor: _Palette.coral,
    color: Color(0xffffffff),
    fontSize: 14,
    fontWeight: FontWeight.w700,
    borderRadius: BorderRadius.all(Radius.circular(14)),
    cursor: SystemMouseCursors.click,
    onHover: Style(bgColor: _Palette.coralDeep),
    onTap: Style(bgColor: _Palette.coralPressed),
  );
  static const _dialogGhost = Style(
    height: 44,
    padding: EdgeInsets.symmetric(horizontal: 16),
    bgColor: _Palette.soft,
    color: _Palette.coralDeep,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    borderRadius: BorderRadius.all(Radius.circular(14)),
    cursor: SystemMouseCursors.click,
    onHover: Style(bgColor: Color(0xffffe4da)),
    onTap: Style(bgColor: Color(0xffffd8ca)),
  );
}

/// 品牌 Hero：左边是标题、说明和两个入口，右边是一条在泡泡里游泳的鱼。
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onDialog, required this.onToast});

  final VoidCallback onDialog, onToast;

  @override
  Widget build(BuildContext context) {
    final intro = _HeroIntro(onDialog: onDialog, onToast: onToast);
    return Div(
      style: const Style(
        padding: EdgeInsets.all(28),
        sm: Style(padding: EdgeInsets.all(22)),
        borderRadius: BorderRadius.all(Radius.circular(32)),
        gradient: LinearGradient(angle: 135, colors: [Color(0xffff7d68), Color(0xffff9a74)]),
        boxShadow: [BoxShadow(color: Color(0x33ff6b57), blurRadius: 40, offset: Offset(0, 18))],
        color: Color(0xffffffff),
      ),
      child: context.md
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 28, children: [intro, const _HeroArt()])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 32,
              children: [
                Expanded(child: intro),
                const _HeroArt(),
              ],
            ),
    );
  }
}

class _HeroIntro extends StatelessWidget {
  const _HeroIntro({required this.onDialog, required this.onToast});

  final VoidCallback onDialog, onToast;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 24,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                const Div(
                  style: Style(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    bgColor: Color(0xffffffff),
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                    boxShadow: [BoxShadow(color: Color(0x26a83a25), blurRadius: 14, offset: Offset(0, 6))],
                    iconSize: 30,
                    iconColor: _Palette.coral,
                  ),
                  child: Icon.svg(_Icons.fishLogo),
                ),
                const Div(
                  style: Style(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: .3),
                  child: '大肥鱼 UI',
                ),
              ],
            ),
            const _GlassChip(label: 'FISH DESIGN SYSTEM'),
          ],
        ),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Div(
              style: Style(
                fontSize: 38,
                fontWeight: FontWeight.w800,
                lineHeight: 1.25,
                letterSpacing: .2,
                sm: Style(fontSize: 28),
              ),
              child: '把基础组件，\n做得温柔一点。',
            ),
            Div(
              style: Style(fontSize: 14, lineHeight: 1.75, color: Color(0xe6ffffff)),
              child: '一套以 Div 为视觉底座、复用 core_widgets 交互组件的基础组件练习：圆润的按钮、会呼吸的开关、刚刚好的反馈——克制，但不无聊。',
            ),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            Button(
              style: _primary,
              onTap: (_) => onDialog(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: const [
                  Icon.svg(_Icons.sparkle),
                  Div(child: '打开对话框'),
                ],
              ),
            ),
            Button(
              style: _ghost,
              onTap: (_) => onToast(),
              child: const Div(child: '发条轻提示'),
            ),
          ],
        ),
        const Wrap(
          spacing: 28,
          runSpacing: 14,
          children: [
            _Stat(value: '12+', label: '基础组件'),
            _Stat(value: 'Style', label: '统一外观'),
            _Stat(value: '1 条', label: '爱你的鱼'),
          ],
        ),
      ],
    );
  }

  static const _primary = Style(
    height: 44,
    padding: EdgeInsets.symmetric(horizontal: 20),
    bgColor: Color(0xffffffff),
    color: _Palette.coralDeep,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    borderRadius: BorderRadius.all(Radius.circular(14)),
    cursor: SystemMouseCursors.click,
    iconSize: 16,
    iconColor: _Palette.coral,
    boxShadow: [BoxShadow(color: Color(0x26a83a25), blurRadius: 16, offset: Offset(0, 6))],
    onHover: Style(bgColor: Color(0xfffff3ee)),
    onTap: Style(bgColor: Color(0xffffe4da)),
    onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineOffset: 2, outlineColor: Color(0xffffffff))),
  );
  static const _ghost = Style(
    height: 44,
    padding: EdgeInsets.symmetric(horizontal: 20),
    color: Color(0xffffffff),
    fontSize: 14,
    fontWeight: FontWeight.w600,
    borderRadius: BorderRadius.all(Radius.circular(14)),
    border: Border.all(borderColor: Color(0x59ffffff)),
    cursor: SystemMouseCursors.click,
    onHover: Style(bgColor: Color(0x1affffff)),
    onTap: Style(bgColor: Color(0x33ffffff)),
    onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineOffset: 2, outlineColor: Color(0xffffffff))),
  );
}

class _HeroArt extends StatelessWidget {
  const _HeroArt();

  @override
  Widget build(BuildContext context) {
    return Div(
      style: const Style(width: 248, sm: Style(width: 200)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              const Div(
                style: Style(
                  width: 224,
                  height: 224,
                  alignment: Alignment.center,
                  borderRadius: BorderRadius.all(Radius.circular(112)),
                  bgColor: Color(0x24ffffff),
                  border: Border.all(borderColor: Color(0x47ffffff), borderWidth: 1.5),
                  iconSize: 190,
                  sm: Style(
                    width: 184,
                    height: 184,
                    borderRadius: BorderRadius.all(Radius.circular(92)),
                    iconSize: 154,
                  ),
                ),
                child: Icon.svg(_Icons.fishIllustration),
              ),
              const Positioned(top: 22, right: 18, child: _Bubble(size: 20, alpha: .5)),
              const Positioned(top: 58, right: 6, child: _Bubble(size: 10, alpha: .36)),
              const Positioned(bottom: 34, left: 14, child: _Bubble(size: 14, alpha: .4)),
            ],
          ),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _GlassChip(label: 'Button'),
              _GlassChip(label: 'Input'),
              _GlassChip(label: 'Toast'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size, required this.alpha});

  final double size, alpha;

  @override
  Widget build(BuildContext context) => Div(
    style: Style(
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(size / 2),
      bgColor: const Color(0xffffffff).withValues(alpha: alpha),
      border: Border.all(borderColor: const Color(0x40ffffff)),
    ),
  );
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Div(
    style: const Style(
      padding: EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      bgColor: Color(0x26ffffff),
      border: Border.all(borderColor: Color(0x40ffffff)),
      borderRadius: BorderRadius.all(Radius.circular(999)),
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.1,
    ),
    child: label,
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value, label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      Div(
        style: const Style(fontSize: 22, fontWeight: FontWeight.w800, lineHeight: 1.1),
        child: value,
      ),
      Div(
        style: const Style(fontSize: 12, color: Color(0xb3ffffff)),
        child: label,
      ),
    ],
  );
}

/// 统一的章节标题：小眉题、主标题、说明，再放内容。
class _Section extends StatelessWidget {
  const _Section({required this.eyebrow, required this.title, required this.description, required this.child});

  final String eyebrow, title, description;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Row(
        spacing: 8,
        children: [
          const Div(
            style: Style(
              width: 18,
              height: 2,
              bgColor: _Palette.coral,
              borderRadius: BorderRadius.all(Radius.circular(1)),
            ),
          ),
          Div(
            style: const Style(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.8,
              color: _Palette.coralDeep,
            ),
            child: eyebrow,
          ),
        ],
      ),
      Div(
        style: const Style(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          lineHeight: 1.35,
          color: _Palette.ink,
          sm: Style(fontSize: 21),
        ),
        child: title,
      ),
      Div(
        style: const Style(fontSize: 14, lineHeight: 1.7, color: _Palette.muted, sm: Style(fontSize: 13)),
        child: description,
      ),
      Div(
        style: const Style(margin: EdgeInsets.only(top: 10)),
        child: child,
      ),
    ],
  );
}

/// 白色圆角卡片，统一内边距、细边框和很轻的暖色阴影。
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Div(
    style: const Style(
      padding: EdgeInsets.all(24),
      sm: Style(padding: EdgeInsets.all(18)),
      bgColor: _Palette.surface,
      borderRadius: BorderRadius.all(Radius.circular(24)),
      border: Border.all(borderColor: _Palette.line),
      boxShadow: [BoxShadow(color: Color(0x0d7a4a33), blurRadius: 30, offset: Offset(0, 14))],
    ),
    child: child,
  );
}

class _MiniTitle extends StatelessWidget {
  const _MiniTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Div(
    style: const Style(fontSize: 13, fontWeight: FontWeight.w700, color: _Palette.ink),
    child: title,
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Div(
    style: const Style(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      bgColor: _Palette.soft,
      color: _Palette.coralDeep,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      borderRadius: BorderRadius.all(Radius.circular(999)),
    ),
    child: label,
  );
}

class _TokensPanel extends StatelessWidget {
  const _TokensPanel();

  @override
  Widget build(BuildContext context) {
    const palette = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        _MiniTitle('色彩'),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            _Swatch(name: '珊瑚', hex: '#FF6B57', color: _Palette.coral),
            _Swatch(name: '蜜桃', hex: '#FFD9CF', color: _Palette.peach),
            _Swatch(name: '奶油', hex: '#FFF8F2', color: _Palette.cream, outlined: true),
            _Swatch(name: '墨蓝', hex: '#20242E', color: _Palette.ink),
            _Swatch(name: '薄荷', hex: '#1FA98B', color: _Palette.mint),
          ],
        ),
      ],
    );
    const type = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        _MiniTitle('字体'),
        _TypeSample(text: '大肥鱼', spec: 'Display · 32 / 800', size: 32, weight: FontWeight.w800, lineHeight: 1.1),
        _TypeSample(text: '把组件做得温柔一点', spec: 'Title · 18 / 600', size: 18, weight: FontWeight.w600, lineHeight: 1.3),
        _TypeSample(
          text: '正文保持舒适的呼吸感。',
          spec: 'Body · 14 / 400',
          size: 14,
          weight: FontWeight.w400,
          lineHeight: 1.5,
          muted: true,
        ),
      ],
    );
    return _Panel(
      child: context.md
          ? const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 24,
              children: [
                palette,
                Divider(color: _Palette.line),
                type,
              ],
            )
          : const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 36,
              children: [
                Expanded(child: palette),
                Div(style: Style(width: 300), child: type),
              ],
            ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.name, required this.hex, required this.color, this.outlined = false});

  final String name, hex;
  final Color color;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Div(
        style: Style(
          width: 88,
          height: 58,
          borderRadius: BorderRadius.circular(16),
          bgColor: color,
          border: outlined ? Border.all(borderColor: _Palette.line) : null,
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Div(
            style: const Style(fontSize: 13, fontWeight: FontWeight.w600, color: _Palette.ink),
            child: name,
          ),
          Div(
            style: const Style(fontSize: 11, color: _Palette.muted, letterSpacing: .4),
            child: hex,
          ),
        ],
      ),
    ],
  );
}

class _TypeSample extends StatelessWidget {
  const _TypeSample({
    required this.text,
    required this.spec,
    required this.size,
    required this.weight,
    required this.lineHeight,
    this.muted = false,
  });

  final String text, spec;
  final double size, lineHeight;
  final FontWeight weight;
  final bool muted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Div(
        style: Style(
          fontSize: size,
          fontWeight: weight,
          lineHeight: lineHeight,
          color: muted ? _Palette.muted : _Palette.ink,
        ),
        child: text,
      ),
      Div(
        style: const Style(fontSize: 11, color: Color(0xffb3a8a1), letterSpacing: .3),
        child: spec,
      ),
    ],
  );
}

class _ButtonsPanel extends StatelessWidget {
  const _ButtonsPanel({required this.clicks, required this.onTap, required this.onReset});

  final int clicks;
  final VoidCallback onTap, onReset;

  static const _base = Style(
    height: 44,
    padding: EdgeInsets.symmetric(horizontal: 18),
    fontSize: 14,
    fontWeight: FontWeight.w600,
    borderRadius: BorderRadius.all(Radius.circular(14)),
    cursor: SystemMouseCursors.click,
    iconSize: 16,
    transition: [.all(Duration(milliseconds: 160))],
    onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineOffset: 2, outlineColor: _Palette.coral)),
    onDisabled: Style(opacity: .38, cursor: SystemMouseCursors.forbidden),
  );
  static final _primary = _base.merge(
    const Style(
      bgColor: _Palette.coral,
      color: Color(0xffffffff),
      iconColor: Color(0xffffffff),
      boxShadow: [BoxShadow(color: Color(0x33ff6b57), blurRadius: 16, offset: Offset(0, 6))],
      onHover: Style(bgColor: _Palette.coralDeep),
      onTap: Style(bgColor: _Palette.coralPressed),
    ),
  );
  static final _secondary = _base.merge(
    const Style(
      bgColor: Color(0xfffff0eb),
      color: _Palette.coralDeep,
      iconColor: _Palette.coralDeep,
      onHover: Style(bgColor: Color(0xffffe4da)),
      onTap: Style(bgColor: Color(0xffffd7c9)),
    ),
  );
  static final _outline = _base.merge(
    const Style(
      bgColor: Color(0xffffffff),
      color: _Palette.ink,
      iconColor: _Palette.ink,
      border: Border.all(borderColor: _Palette.line),
      onHover: Style(
        bgColor: Color(0xfffff8f3),
        border: Border.all(borderColor: Color(0xfff0c9bb)),
      ),
      onTap: Style(bgColor: Color(0xfffff1e9)),
    ),
  );
  static final _ghost = _base.merge(
    const Style(
      color: _Palette.muted,
      iconColor: _Palette.muted,
      onHover: Style(bgColor: Color(0xfff8efe8), color: _Palette.ink),
      onTap: Style(bgColor: Color(0xfff2e4db)),
    ),
  );
  static final _tiny = _base.merge(
    const Style(
      height: 34,
      padding: EdgeInsets.symmetric(horizontal: 12),
      fontSize: 12,
      color: _Palette.muted,
      bgColor: Color(0xfffff8f3),
      onHover: Style(bgColor: Color(0xfff8efe8)),
    ),
  );

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 18,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Button(
              style: _primary,
              onTap: (_) => onTap(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: const [
                  Icon.svg(_Icons.sparkle),
                  Div(child: '点我一下'),
                ],
              ),
            ),
            Button(
              style: _secondary,
              onTap: (_) {},
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: const [
                  Icon.svg(_Icons.heart),
                  Div(child: '收藏'),
                ],
              ),
            ),
            Button(
              style: _outline,
              onTap: (_) {},
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: const [
                  Icon.svg(_Icons.copy),
                  Div(child: '复制'),
                ],
              ),
            ),
            Button(
              style: _ghost,
              onTap: (_) {},
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: const [
                  Icon.svg(_Icons.arrow),
                  Div(child: '了解更多'),
                ],
              ),
            ),
            Button(
              style: _primary,
              disabled: true,
              child: const Div(child: '不可用'),
            ),
          ],
        ),
        const Divider(color: _Palette.line),
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Div(
                style: const Style(fontSize: 13, color: _Palette.muted, lineHeight: 1.5),
                child: '主按钮已经陪你点了 $clicks 次',
              ),
            ),
            Button(
              style: _tiny,
              disabled: clicks == 0,
              onTap: (_) => onReset(),
              child: const Div(child: '清零'),
            ),
          ],
        ),
      ],
    ),
  );
}

class _FormsPanel extends StatelessWidget {
  const _FormsPanel({
    required this.name,
    required this.sweetness,
    required this.notify,
    required this.softMotion,
    required this.remember,
    required this.onNotify,
    required this.onSoftMotion,
    required this.onRemember,
  });

  final ValueNotifier<String> name;
  final ValueNotifier<double> sweetness;
  final bool notify, softMotion, remember;
  final ValueChanged<bool> onNotify, onSoftMotion, onRemember;

  static const _inputStyle = Style(
    height: 46,
    padding: EdgeInsets.symmetric(horizontal: 14),
    bgColor: Color(0xfffffdfb),
    border: Border.all(borderColor: Color(0xffefe2d9)),
    borderRadius: BorderRadius.all(Radius.circular(14)),
    fontSize: 14,
    color: _Palette.ink,
    onFocusWithin: Style(border: Border.all(borderColor: _Palette.coral)),
  );

  @override
  Widget build(BuildContext context) {
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        const _MiniTitle('你的称呼'),
        Input(
          modelValue: name,
          style: _inputStyle,
          themeData: const .new(placeholderStyle: .new(color: .new(0xffb9aea6), fontSize: 14)),
          placeholder: '比如：大坏蛋',
          maxLength: 12,
        ),
        ListenableBuilder(
          listenable: name,
          builder: (context, _) {
            final text = name.value.trim().isEmpty ? '大坏蛋' : name.value.trim();
            return Div(
              style: const Style(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                bgColor: _Palette.soft,
                borderRadius: BorderRadius.all(Radius.circular(14)),
                color: _Palette.coralDeep,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                iconSize: 15,
                iconColor: _Palette.coral,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  const Icon.svg(_Icons.sparkle),
                  Flexible(child: Div(child: '你好，$text～欢迎来到大肥鱼 UI')),
                ],
              ),
            );
          },
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Checkbox.toggle(
              value: remember,
              onChanged: onRemember,
              builder: _checkboxMark,
              style: const Style(
                cursor: SystemMouseCursors.click,
                padding: EdgeInsets.symmetric(vertical: 4),
                onFocusVisible: Style(
                  outline: Outline(outlineWidth: 2, outlineOffset: 3, outlineColor: _Palette.coral),
                ),
              ),
            ),
            const Div(
              style: Style(fontSize: 12, color: _Palette.muted, lineHeight: 1.65),
              child: '输入框用一条细线回应焦点，开关和滑块把状态画成看得见的动作。',
            ),
          ],
        ),
      ],
    );
    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        Div(
          style: const Style(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            bgColor: Color(0xfffffbf8),
            borderRadius: BorderRadius.all(Radius.circular(18)),
            border: Border.all(borderColor: _Palette.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _switchRow(title: '消息提醒', subtitle: '有新组件时轻轻敲门', value: notify, onChanged: onNotify),
              const Divider(color: Color(0xfff4eae3)),
              _switchRow(title: '柔和动效', subtitle: '把过渡调成奶油质地', value: softMotion, onChanged: onSoftMotion),
              const Divider(color: Color(0xfff4eae3)),
              _switchRow(title: '夜间模式', subtitle: '留一点白，不急着上黑', value: false, disabled: true),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Row(
              children: [
                const Expanded(child: _MiniTitle('今日甜度')),
                ValueListenableBuilder<double>(
                  valueListenable: sweetness,
                  builder: (context, value, child) => Div(
                    style: const Style(fontSize: 13, fontWeight: FontWeight.w700, color: _Palette.coralDeep),
                    child: '${value.round()}%',
                  ),
                ),
              ],
            ),
            Slider<double>(
              modelValue: sweetness,
              min: 0,
              max: 100,
              step: 1,
              valueLabelDisplay: SliderValueLabelDisplay.off,
              style: .new(
                vars: {Tokens.slider: SliderThemeData(trackHeight: 6, thumbSize: .square(20), builder: _sliderSkin)},
              ),
            ),
            const Div(
              style: Style(fontSize: 12, color: _Palette.muted, lineHeight: 1.65),
              child: '拖动滑块，数字会跟着甜度一起变。',
            ),
          ],
        ),
      ],
    );
    return _Panel(
      child: context.md
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 26, children: [fields, choices])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 36,
              children: [
                Expanded(child: fields),
                Expanded(child: choices),
              ],
            ),
    );
  }

  /// 整行都能点的开关：标题、说明和轨道共用同一个焦点与点击区域。
  static Widget _switchRow({
    required String title,
    required String subtitle,
    required bool value,
    ValueChanged<bool>? onChanged,
    bool disabled = false,
  }) => Switch(
    value: value,
    disabled: disabled,
    onChanged: onChanged,
    style: const Style(
      cursor: SystemMouseCursors.click,
      onDisabled: Style(cursor: SystemMouseCursors.forbidden, opacity: .55),
    ),
    builder: _switchTrack,
    labelBuilder: (indicator) => Div(
      style: const Style(padding: EdgeInsets.symmetric(vertical: 12)),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Div(
                  style: const Style(fontSize: 14, fontWeight: FontWeight.w600, color: _Palette.ink),
                  child: title,
                ),
                Div(
                  style: const Style(fontSize: 12, color: _Palette.muted, lineHeight: 1.4),
                  child: subtitle,
                ),
              ],
            ),
          ),
          indicator,
        ],
      ),
    ),
  );

  /// 开关轨道用 Div 画，选中态通过 Div.of 读取。
  static Widget _switchTrack(BuildContext context, bool loading) {
    final state = Div.of(context);
    return Div(
      style: Style(
        width: 48,
        height: 28,
        padding: const EdgeInsets.all(3),
        borderRadius: BorderRadius.circular(14),
        alignment: state.isSelected ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        bgColor: state.isSelected ? _Palette.coral : const Color(0xffeadfd7),
        cursor: state.isDisabled || loading ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        opacity: state.isDisabled ? .45 : 1,
        outline: state.hasFocusVisible
            ? const Outline(outlineWidth: 2, outlineOffset: 2, outlineColor: _Palette.coral)
            : null,
        transition: const [.all(Duration(milliseconds: 180))],
      ),
      child: Div(
        style: const Style(
          width: 22,
          height: 22,
          borderRadius: BorderRadius.all(Radius.circular(11)),
          bgColor: Color(0xffffffff),
          boxShadow: [BoxShadow(color: Color(0x1f7a4a33), blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: loading
            ? const Div(
                style: Style(fontSize: 10, alignment: Alignment.center),
                child: '…',
              )
            : null,
      ),
    );
  }

  /// 复选框的标记和文字都放在可点击的 item 里，整行共用一次点击。
  static Widget _checkboxMark(BuildContext context, bool? checked) {
    final selected = checked == true;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Div(
          style: Style(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            borderRadius: BorderRadius.circular(6),
            bgColor: selected ? _Palette.coral : const Color(0xfffffdfb),
            border: Border.all(borderColor: selected ? _Palette.coral : const Color(0xffe6d6cc)),
            transition: const [.all(Duration(milliseconds: 140))],
            iconSize: 13,
            iconColor: const Color(0xffffffff),
          ),
          child: selected ? const Icon.svg(_Icons.check) : null,
        ),
        const Div(
          style: Style(fontSize: 13, color: _Palette.ink),
          child: '记住这条小鱼',
        ),
      ],
    );
  }

  /// 滑块的轨道、填充和圆钮都交给页面声明，Slider 只负责定位和拖动。
  static SliderStyle _sliderSkin(BuildContext context, SliderState state) => .new(
    style: const Style(cursor: SystemMouseCursors.click, onDisabled: Style(opacity: .4)),
    rail: const Div(
      style: Style(bgColor: Color(0xfff3e6de), borderRadius: BorderRadius.all(Radius.circular(3))),
    ),
    fill: const Div(
      style: Style(bgColor: _Palette.coral, borderRadius: BorderRadius.all(Radius.circular(3))),
    ),
    thumbBuilder: (_, index) => Div(
      style: Style(
        bgColor: const Color(0xffffffff),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(borderWidth: state.isThumbPressed(index) ? 5 : 3, borderColor: _Palette.coral),
        outline: state.isThumbFocused(index) || state.isThumbHovered(index)
            ? const Outline(outlineColor: Color(0x33ff6b57), outlineWidth: 4)
            : null,
        boxShadow: const [BoxShadow(color: Color(0x1f7a4a33), blurRadius: 6, offset: Offset(0, 2))],
      ),
    ),
  );
}

class _FeedbackPanel extends StatelessWidget {
  const _FeedbackPanel();

  static const _tagStyle = Style(
    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    borderRadius: BorderRadius.all(Radius.circular(999)),
    bgColor: _Palette.soft,
    color: _Palette.coralDeep,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    cursor: SystemMouseCursors.click,
    onHover: Style(bgColor: Color(0xffffe4da)),
    onSelected: Style(bgColor: _Palette.coral, color: Color(0xffffffff)),
    onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineOffset: 2, outlineColor: _Palette.coral)),
    transition: [.all(Duration(milliseconds: 140))],
  );

  @override
  Widget build(BuildContext context) {
    final tags = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const _MiniTitle('标签 Tag'),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Tag(label: '圆润', style: _tagStyle),
            Tag(label: '温柔', style: _tagStyle),
            Tag.toggle(label: '可点击', style: _tagStyle),
            Tag(label: '大肥鱼严选', style: _tagStyle),
          ],
        ),
        const Div(
          style: Style(fontSize: 12, color: _Palette.muted),
          child: '点一下“可点击”，它会换一身珊瑚色。',
        ),
      ],
    );
    final badges = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const _MiniTitle('徽章 Badge'),
        Row(
          spacing: 16,
          children: [
            Badge(
              value: 3,
              bgColor: _Palette.coral,
              child: const _BadgeTile(color: _Palette.soft, icon: _Icons.bell, iconColor: _Palette.coralDeep),
            ),
            Badge(
              value: 'NEW',
              bgColor: _Palette.mint,
              child: const _BadgeTile(color: Color(0xffe9f7f2), icon: _Icons.sparkle, iconColor: _Palette.mint),
            ),
          ],
        ),
        const Div(
          style: Style(fontSize: 12, color: _Palette.muted),
          child: '数字和文字都能贴在右上角。',
        ),
      ],
    );
    final progress = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const _MiniTitle('进度 Progress'),
        Row(
          spacing: 16,
          children: [
            Progress.circle(
              value: 8,
              max: 12,
              color: _Palette.coral,
              trackColor: const Color(0xfff4e7df),
              strokeWidth: 10,
              style: const Style(width: 92, height: 92),
              contentBuilder: (context, value) => Div(
                style: const Style(fontSize: 16, fontWeight: FontWeight.w700, color: _Palette.ink),
                child: '${value.percentage.round()}%',
              ),
            ),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Div(
                    style: Style(fontSize: 14, fontWeight: FontWeight.w600, color: _Palette.ink),
                    child: '组件收集进度',
                  ),
                  Div(
                    style: Style(fontSize: 12, color: _Palette.muted, lineHeight: 1.5),
                    child: '12 个组件，已经点亮 8 个。',
                  ),
                ],
              ),
            ),
          ],
        ),
        const Div(
          style: Style(fontSize: 12, color: _Palette.muted),
          child: '圆环中央留了一小块位置，可以放数字或图标。',
        ),
      ],
    );
    return _Panel(
      child: context.md
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 24,
              children: [
                tags,
                const Divider(color: _Palette.line),
                badges,
                const Divider(color: _Palette.line),
                progress,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 28,
              children: [
                Expanded(child: tags),
                Expanded(child: badges),
                Expanded(child: progress),
              ],
            ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.color, required this.icon, required this.iconColor});

  final Color color, iconColor;
  final String icon;

  @override
  Widget build(BuildContext context) => Div(
    style: Style(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      bgColor: color,
      borderRadius: BorderRadius.circular(16),
      iconSize: 24,
      iconColor: iconColor,
    ),
    child: Icon.svg(icon),
  );
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) => const Column(
    spacing: 10,
    children: [
      Divider(color: _Palette.line),
      Div(
        style: Style(iconSize: 30, iconColor: _Palette.coral, widthFactor: 1, heightFactor: 1),
        child: Icon.svg(_Icons.fishLogo),
      ),
      Column(
        spacing: 4,
        children: [
          Div(
            style: Style(fontSize: 13, fontWeight: FontWeight.w700, color: _Palette.ink),
            child: '大肥鱼 UI',
          ),
          Div(
            style: Style(fontSize: 12, color: _Palette.muted, textAlign: TextAlign.center, lineHeight: 1.6),
            child: '用 Div 与 Style 拼出来的温柔 · 所有组件都可以再可爱一点',
          ),
        ],
      ),
    ],
  );
}

/// 页面统一的暖色色板。
abstract final class _Palette {
  static const coral = Color(0xffff6b57);
  static const coralDeep = Color(0xffe5503c);
  static const coralPressed = Color(0xffd04531);
  static const peach = Color(0xffffd9cf);
  static const cream = Color(0xfffff8f2);
  static const surface = Color(0xffffffff);
  static const ink = Color(0xff20242e);
  static const muted = Color(0xff7c7480);
  static const line = Color(0xfff0e3da);
  static const soft = Color(0xfffff1eb);
  static const mint = Color(0xff1fa98b);
}

/// 内联 SVG 图标，颜色全部走 currentColor，方便随状态换色。
abstract final class _Icons {
  static const fishLogo =
      '<svg viewBox="0 0 64 64"><ellipse cx="27" cy="34" rx="18" ry="12.5" fill="currentColor"/>'
      '<path d="M44 34 59 23q-4 11 0 22Z" fill="currentColor"/>'
      '<circle cx="21" cy="31" r="2.6" fill="#ffffff"/>'
      '<path d="M17 39q6 4.5 12 .5" fill="none" stroke="#ffd6cc" stroke-width="2.4" stroke-linecap="round"/></svg>';
  static const fishIllustration =
      '<svg viewBox="0 0 220 160"><path d="M142 82 206 44q-10 38 0 76Z" fill="#ffffff" opacity=".9"/>'
      '<path d="M82 42q12-28 42-18-12 12-16 24Z" fill="#ffffff" opacity=".8"/>'
      '<ellipse cx="86" cy="82" rx="62" ry="41" fill="#ffffff"/>'
      '<path d="M74 116q12 24 38 16-12-12-14-22Z" fill="#ffffff" opacity=".7"/>'
      '<circle cx="62" cy="74" r="8" fill="#ff6b57"/>'
      '<circle cx="65" cy="71" r="2.6" fill="#ffffff"/>'
      '<path d="M54 95q14 10 28 2" fill="none" stroke="#ffc6b8" stroke-width="5" stroke-linecap="round"/>'
      '<circle cx="49" cy="90" r="7" fill="#ffd0c4" opacity=".85"/>'
      '<path d="M96 62q10 8 0 16m14-12q10 8 0 16" fill="none" stroke="#ffd9cf" stroke-width="4" stroke-linecap="round"/></svg>';
  static const sparkle =
      '<svg viewBox="0 0 24 24"><path d="M12 2.5c.7 5 2.8 7.1 7.8 7.8-5 .7-7.1 2.8-7.8 7.8-.7-5-2.8-7.1-7.8-7.8 5-.7 7.1-2.8 7.8-7.8Z" fill="currentColor"/>'
      '<path d="M19 16.5c.3 2 1.2 2.9 3.2 3.2-2 .3-2.9 1.2-3.2 3.2-.3-2-1.2-2.9-3.2-3.2 2-.3 2.9-1.2 3.2-3.2Z" fill="currentColor" opacity=".7"/></svg>';
  static const check =
      '<svg viewBox="0 0 24 24"><path d="M5 12.5 9.6 17 19 7.5" fill="none" stroke="currentColor" '
      'stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  static const heart =
      '<svg viewBox="0 0 24 24"><path d="M12 20s-7.5-4.6-7.5-9.6A4.4 4.4 0 0 1 12 7.7a4.4 4.4 0 0 1 7.5 2.7C19.5 15.4 12 20 12 20Z" '
      'fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"/></svg>';
  static const copy =
      '<svg viewBox="0 0 24 24"><rect x="8" y="8" width="11" height="11" rx="2.5" fill="none" stroke="currentColor" stroke-width="1.8"/>'
      '<path d="M16 8V6.5A2.5 2.5 0 0 0 13.5 4h-7A2.5 2.5 0 0 0 4 6.5v7A2.5 2.5 0 0 0 6.5 16H8" '
      'fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>';
  static const arrow =
      '<svg viewBox="0 0 24 24"><path d="M5 12h14m-6-6 6 6-6 6" fill="none" stroke="currentColor" '
      'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  static const bell =
      '<svg viewBox="0 0 24 24"><path d="M6.5 10a5.5 5.5 0 0 1 11 0c0 4 1.5 5.5 1.5 5.5H5S6.5 14 6.5 10Z" '
      'fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"/>'
      '<path d="M10 18.5a2.2 2.2 0 0 0 4 0" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>';
}
