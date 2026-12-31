import 'package:win_example/src/ui.dart';

import 'session.dart';

/// 仅在辅助阅读打开时订阅焦点变化。优先使用公开控件名称，不读取编辑内容、
/// 键值、密码或控件的调试字符串。实际播报由使用者现有的辅助技术接收。
class FocusReader extends StatefulWidget {
  const FocusReader({super.key});
  @override
  State<FocusReader> createState() => _ReaderState();
}

class _ReaderState extends State<FocusReader> {
  String? _summary;
  bool _scheduled = false;
  bool _top = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_schedule);
    _schedule();
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final node = FocusManager.instance.primaryFocus;
      final source = node?.context;
      String? summary;
      String? role;
      if (source != null && source.mounted) {
        source.visitAncestorElements((ancestor) {
          final w = ancestor.widget;
          String? name(Object? value) => value is String && value.trim().isNotEmpty ? value : null;
          switch (w) {
            case WinInput():
              summary = w.obscureText ? '密码输入框' : '${name(w.placeholder) ?? ''} 输入框';
            case Button():
              summary = '${w.semanticLabel ?? name(w.child) ?? ''} 按钮';
            case WinCommandButton():
              final label = w.semanticLabel ?? w.tooltip ?? name(w.child);
              if (label != null) summary = '$label 按钮';
            case WinHyperlink():
              summary = '${w.label} 链接';
            case Radio():
              summary = '${name(w.label) ?? ''} 单选按钮';
            case Checkbox():
              summary = '${name(w.label) ?? ''} 复选框';
            case Switch():
              role = '开关 ${name(w.label) ?? ''}';
            case Slider<double>():
              summary = '滑块 ${(w.modelValue?.value ?? w.value ?? w.min).round()}';
            case WinComboBox():
              summary = '${w.semanticLabel ?? ''} 组合框';
            case WinNavigationTile():
              summary = '${w.title} 导航';
            case Div():
              final label = name(w.semantics?.properties.label);
              if (role != null && label != null) summary = '$label $role';
          }
          return summary == null;
        });
      }
      final root = context.findRenderObject(), element = source?.findRenderObject();
      var top = false;
      if (root is RenderBox && root.hasSize && element is RenderBox && element.attached && element.hasSize) {
        final center = root.globalToLocal(element.localToGlobal(element.size.center(Offset.zero)));
        top = center.dy > root.size.height * .64;
      }
      final text = (summary ?? role)?.trim();
      if (_summary != text || _top != top) {
        setState(() {
          _summary = text;
          _top = top;
        });
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_schedule);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = DesktopSession.of(context);
    final label = _summary ?? s.windows.active?.title ?? '桌面';
    return Div(
      semantics: .new(
        properties: SemanticsProperties(label: label, liveRegion: s.prefs.announceFocus),
      ),
      child: IgnorePointer(
        child: Div(
          semantics: const .new(exclude: true),
          style: .new(alignment: _top ? .topCenter : .bottomCenter, width: '100%', height: '100%'),
          child: !s.prefs.showFocusLabel
              ? const SizedBox.shrink()
              : Padding(
                  padding: const .all(12),
                  child: Div(
                    style: .new(
                      bgColor: const .new(0xf20b0b0b),
                      border: .all(borderColor: const .new(0xff79ddff), borderWidth: 2),
                    ),
                    child: Padding(
                      padding: const .symmetric(horizontal: 14, vertical: 8),
                      child: Text(
                        label,
                        key: const ValueKey('focus-description'),
                        style: .new(
                          color: const .new(0xffffffff),
                          fontSize: 17,
                          lineHeight: 1.4,
                          maxLines: 2,
                          textOverflow: .ellipsis,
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
