import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/session.dart';
import 'catalog.dart';
import 'layout.dart';

/// 桌面“Windows 控件”的启动入口。目录和每个示例都有自己的窗口、焦点及生命周期。
class const ControlGallery({super.key, required final DesktopSession session}) extends StatefulWidget {
  static WindowContent open(DesktopSession desktop, AppInstance instance) {
    final sample = ControlSample.all.where((s) => s.id == instance.route.value).firstOrNull;
    if (sample == null) return .new(child: ControlGallery(session: desktop));
    return .new(
      title: '${sample.title} - Windows 控件',
      initialSize: sample.size,
      child: _SampleWindow(sample: sample, session: desktop),
    );
  }

  @override
  State<ControlGallery> createState() => _GalleryState();
}

class _GalleryState extends State<ControlGallery> {
  final _search = GlobalKey<WinSearchBoxState<String>>();
  final _scroll = GlobalKey<ScrollState>();
  String _query = '';

  void _open(ControlSample sample) => widget.session.launch(.controls, page: sample.id);

  void _filter(String value) {
    final query = value.trim().toLowerCase();
    if (query == _query) return;
    setState(() => _query = query);
    _scroll.currentState?.jumpTo(0);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return .ignored;
    if (const Shortcut(.keyF, control: true).matches(event)) {
      _search.currentState?.requestFocus(selectAll: true);
      return .handled;
    }
    if (_query.isNotEmpty && const Shortcut(.escape).matches(event)) {
      _search.currentState?.clear();
      return .handled;
    }
    return .ignored;
  }

  /// 先按类名完整匹配，避免“WinMenu”误开“WinMenuButton”。
  List<ControlSample> _results(String query) {
    if (query.isEmpty) return ControlSample.all;
    final found = <ControlSample>[];
    for (final sample in ControlSample.all) {
      if (sample.classes.any((e) => e.toLowerCase() == query) || sample.title == query) {
        found.insert(0, sample);
      } else if (sample.matches(query)) {
        found.add(sample);
      }
    }
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final samples = _results(_query);
    final dark = ThemeModeProvider.isDark(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return WinFluent(
      child: Focus(
        onKeyEvent: _key,
        autofocus: true,
        child: Div(
          style: .new(color: .new(dark ? 0xffffffff : 0xff171717), bgColor: .new(dark ? 0xff101010 : 0xffffffff)),
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              Expanded(
                child: WinScrollFrame(
                  child: Scroll(
                    key: _scroll,
                    children: [
                      Padding(
                        padding: const .fromLTRB(18, 20, 18, 16),
                        child: Column(
                          crossAxisAlignment: .stretch,
                          children: [
                            Center(
                              child: Text('Windows 控件', style: const .new(fontSize: 26, fontWeight: .w300)),
                            ),
                            const SizedBox(height: 14),
                            Center(
                              child: SizedBox(
                                width: 348,
                                child: WinSearchBox<String>(
                                  key: _search,
                                  placeholder: '查找控件或类名',
                                  onChanged: _filter,
                                  onSubmitted: (value) {
                                    final found = _results(value.trim().toLowerCase());
                                    if (found.isNotEmpty) _open(found.first);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (samples.isEmpty)
                              Center(
                                child: Column(
                                  mainAxisSize: .min,
                                  spacing: 12,
                                  children: [
                                    const Text('没有找到匹配的控件。'),
                                    WinHyperlink('显示所有控件', onPressed: () => _search.currentState?.clear()),
                                  ],
                                ),
                              )
                            else
                              LayoutBuilder(
                                builder: (context, box) {
                                  final columns = (box.maxWidth / math.max(209.0, 161 * scale)).floor().clamp(1, 5);
                                  return Wrap(
                                    children: [
                                      for (final sample in samples)
                                        SizedBox(
                                          width: box.maxWidth / columns,
                                          child: WinNavigationTile(
                                            key: ValueKey('demo-${sample.id}'),
                                            title: sample.title,
                                            description: _query.isEmpty ? sample.description : sample.matchText(_query),
                                            icon: WinIcon(sample.icon, size: 32),
                                            onPressed: () => _open(sample),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              WinStatusBar(
                message: DemoLine('${samples.length} 个演示窗口'),
                parts: const [.new(122, DemoLine('Ctrl+F  查找控件'))],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 每个窗口独立维护外观选择。切换外观不替换表单；只有“重置”才销毁这个示例的草稿。
class const _SampleWindow({required final ControlSample sample, required final DesktopSession session})
    extends StatefulWidget {
  @override
  State<_SampleWindow> createState() => _SampleState();
}

class _SampleState extends State<_SampleWindow> {
  late bool _modern = widget.sample.modern;
  int _revision = 0;

  void _open(ControlSample s) => widget.session.launch(.controls, page: s.id);
  void _home() => widget.session.launch(.controls);

  @override
  Widget build(BuildContext context) {
    final sample = widget.sample;
    final dark = ThemeModeProvider.isDark(context);
    final high = MediaQuery.highContrastOf(context);
    return Div(
      style: .new(
        bgColor: .new(dark ? 0xff202020 : 0xffffffff),
        color: .new(dark ? 0xfff5f5f5 : 0xff101010),
        fontSize: 13,
        lineHeight: 1.35,
      ),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Div(
            style: .new(
              padding: const .symmetric(horizontal: 5, vertical: 3),
              options: WinComponents.nativeLines,
              border: .only(borderBottom: .new(borderColor: .new(dark ? 0xff555555 : 0xffd9d9d9))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: WinBreadcrumb(
                    leading: const ShellIcon('controls', size: 16),
                    items: [
                      .new(
                        label: 'Windows 控件',
                        onPressed: _home,
                        children: [
                          for (final item in ControlSample.all)
                            .new(title: item.title, selected: item == sample, onPressed: () => _open(item)),
                        ],
                      ),
                      .new(label: sample.title, onPressed: () => _open(sample)),
                    ],
                  ),
                ),
                WinCommandButton(
                  key: const ValueKey('sample-style'),
                  tooltip: _modern ? '切换到经典样式' : '切换到设置样式',
                  selected: _modern,
                  width: 32,
                  height: 26,
                  onPressed: () => setState(() => _modern = !_modern),
                  child: const WinIcon(.personalize),
                ),
                WinCommandButton(
                  key: const ValueKey('sample-copy'),
                  width: 32,
                  height: 26,
                  tooltip: '在新窗口打开',
                  onPressed: () => widget.session.launch(.controls, page: sample.id, newWindow: true),
                  child: const WinIcon(.copy),
                ),
                WinCommandButton(
                  key: const ValueKey('sample-reset'),
                  width: 32,
                  height: 26,
                  tooltip: '重置此示例',
                  onPressed: () => setState(() => _revision++),
                  child: const WinIcon(.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: WinFluent(
              enabled: _modern,
              child: Div(
                style: .new(
                  bgColor: .new(dark ? (high ? 0xff000000 : 0xff252525) : (_modern || high ? 0xffffffff : 0xfff0f0f0)),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_revision),
                  child: WinScrollFrame(
                    child: Scroll(
                      children: [Padding(padding: const .fromLTRB(16, 12, 16, 16), child: sample.child)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          WinStatusBar(
            message: WinTooltip(message: sample.classes.join('\n'), child: DemoLine(sample.classes.join('   ·   '))),
            parts: [.new(96, DemoLine(_modern ? '设置样式' : '经典样式'))],
          ),
        ],
      ),
    );
  }
}
