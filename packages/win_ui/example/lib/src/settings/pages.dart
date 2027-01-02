import 'dart:async';
import 'dart:math' as math;

import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/clock.dart';
import '../desktop/device.dart';
import '../desktop/dock.dart' show DockLayout;
import '../desktop/portrait.dart';
import '../desktop/preferences.dart';
import '../desktop/session.dart';
import '../desktop/start_layout.dart';
import '../desktop/wallpaper.dart';
import '../explorer/app.dart' show VirtualFileDialog;
import '../files/store.dart';
import 'catalog.dart';
import 'model.dart';

part 'system.dart';
part 'sound.dart';
part 'display.dart';
part 'personal.dart';
part 'shell_preview.dart';
part 'devices.dart';
part 'internet.dart';
part 'software.dart';
part 'account.dart';
part 'time.dart';
part 'access.dart';
part 'privacy.dart';
part 'maintenance.dart';
part 'gaming.dart';

/// 当前设置页的正文。菜单和页头固定；窄窗口把相关链接移到正文末尾。
class const SettingsBody({super.key, required final SettingPage page, required final SettingsModel model})
    extends StatefulWidget {
  @override
  State<SettingsBody> createState() => _Page();
}

class _Page extends State<SettingsBody> {
  SettingPage get page => widget.page;
  void open(SettingPage page) => widget.model.open(page);
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  VirtualDevice get device => session.device;
  FileStore get files => session.files;
  bool get dark => prefs.dark;
  Color get muted => Color(dark ? 0xffbdbdbd : 0xff666666);
  Color get edge => Color(dark ? 0xff505050 : 0xffd9d9d9);
  Color get accent => prefs.accent;
  double get scale => MediaQuery.textScalerOf(context).scale(14) / 14;

  /// 只在页内有效的交互状态，导航离开后自动丢弃。持久数据写回会话。
  Object? expanded;
  String filter = '';
  String _caretPreview = '现在输入一些文本';
  int? draft;
  String? result;
  void local(VoidCallback action) => setState(action);
  void change(VoidCallback action) => prefs.update((_) => action());
  void expand(Object key) => local(() => expanded = expanded == key ? null : key);

  Widget block(Widget child, {double top = 0, double bottom = 18}) => Padding(
    padding: EdgeInsets.only(top: top, bottom: bottom),
    child: child,
  );
  Widget heading(String title, {bool first = false}) => block(
    Div(
      semantics: .new(header: true),
      child: Text(title, style: .new(fontSize: 20, lineHeight: 1.4, fontWeight: .w400)),
    ),
    top: first ? 0 : 13,
    bottom: 14,
  );
  Widget note(String label, {bool weak = false, double bottom = 15, bool emphasis = false}) => block(
    Text(
      label,
      style: .new(color: weak ? muted : prefs.foreground, fontWeight: emphasis ? FontWeight.w600 : FontWeight.w400),
    ),
    bottom: bottom,
  );
  Widget divider() => block(
    Div(
      style: .new(height: 1, bgColor: edge, width: '100%'),
    ),
    top: 4,
  );
  Widget link(String text, VoidCallback? onPressed, {WinSymbol? icon, double bottom = 12}) => block(
    WinHyperlink(
      text,
      onPressed: onPressed,
      leading: icon != null ? WinIcon(icon, color: dark ? const Color(0xff70caff) : accent) : null,
    ),
    bottom: bottom,
  );
  Widget to(SettingPage target, {String? label, double bottom = 12}) =>
      link(label ?? target.title, () => open(target), bottom: bottom);
  Widget button(String label, VoidCallback? press, {bool primary = false, double bottom = 18, String? id}) => block(
    Button(
      key: id == null ? null : ValueKey(id),
      type: primary ? .primary : null,
      disabled: press == null,
      onTap: press == null ? null : (_) => press(),
      child: label,
    ),
    bottom: bottom,
  );
  Widget row(Widget first, Widget second, {double gap = 12, double bottom = 18}) => block(
    Row(
      children: [
        first,
        SizedBox(width: gap),
        Expanded(child: second),
      ],
    ),
    bottom: bottom,
  );
  Widget group(List<Widget> children) =>
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children);

  Widget toggle(String title, bool value, ValueChanged<bool>? onChanged, {String? id, double bottom = 20}) {
    return block(
      group([
        if (title.isNotEmpty) note(title, bottom: 8),
        Div(
          semantics: .new(label: title),
          child: Switch(
            key: ValueKey(id ?? title),
            value: value,
            disabled: onChanged == null,
            label: value ? '开' : '关',
            onChanged: onChanged,
          ),
        ),
      ]),
      bottom: bottom,
    );
  }

  Widget check(String title, bool value, ValueChanged<bool>? onChanged, {String? id, double bottom = 13}) => block(
    Checkbox.toggle(
      key: ValueKey(id ?? title),
      value: value,
      disabled: onChanged == null,
      label: title,
      onChanged: onChanged,
    ),
    bottom: bottom,
  );

  Widget option(String title, bool value, VoidCallback? onSelect, {String? subtitle, double bottom = 16}) {
    return block(
      group([
        Radio.toggle(
          toggleable: false,
          key: ValueKey(title),
          value: value,
          label: title,
          disabled: onSelect == null,
          onChanged: (selected) {
            if (selected) onSelect?.call();
          },
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(left: 32, top: 2),
            child: Text(subtitle, style: .new(color: muted)),
          ),
      ]),
      bottom: bottom,
    );
  }

  Widget select<T extends Object>(
    String label,
    T value,
    Map<T, String> items,
    ValueChanged<T>? changed, {
    double width = 280,
    double bottom = 20,
    String? id,
  }) {
    return block(
      group([
        if (label.isNotEmpty) note(label, bottom: 6),
        SizedBox(
          width: width,
          child: Select<T>(
            key: ValueKey(id ?? label),
            value: value,
            semanticLabel: label.isEmpty ? null : label,
            disabled: changed == null,
            options: [for (final item in items.entries) SelectOption(value: item.key, label: item.value)],
            onChanged: (v) {
              if (v != null) changed?.call(v);
            },
          ),
        ),
      ]),
      bottom: bottom,
    );
  }

  Widget slider(
    String label,
    num value,
    ValueChanged<double>? changed, {
    double min = 0,
    double max = 100,
    double step = 1,
    String? id,
    double width = 280,
    double bottom = 20,
    bool showValue = true,
  }) => block(
    group([
      if (label.isNotEmpty) note(label, bottom: 4),
      SizedBox(
        width: width,
        child: Slider<double>(
          key: ValueKey(id ?? label),
          value: value.toDouble(),
          min: min,
          max: max,
          step: step,
          valueLabelDisplay: showValue ? .auto : .off,
          onChanged: changed,
        ),
      ),
    ]),
    bottom: bottom,
  );

  Widget info(Map<String, String> records) {
    return block(
      LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 320 * scale;
          return group([
            for (final item in records.entries)
              block(
                wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: math.min(box.maxWidth * .4, 158 * scale),
                            child: Text(item.key, style: .new(fontWeight: .w600)),
                          ),
                          Expanded(child: Text(item.value)),
                        ],
                      )
                    : group([Text(item.key, style: .new(fontWeight: .w600)), Text(item.value)]),
                bottom: 8,
              ),
          ]);
        },
      ),
      bottom: 10,
    );
  }

  Widget action(
    String title,
    Widget leading,
    VoidCallback? onTap, {
    String? subtitle,
    Widget? trailing,
    String? id,
    bool selected = false,
  }) {
    return WinCommandButton(
      key: ValueKey(id ?? title),
      semanticLabel: subtitle == null ? title : '$title，$subtitle',
      style: const Style(width: '100%', minHeight: 48, padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
      selected: selected,
      onPressed: onTap,
      child: Row(
        children: [
          SizedBox(width: 34, child: Center(child: leading)),
          const SizedBox(width: 12),
          Expanded(
            child: group([
              Text(title, style: .new(fontSize: 14, lineHeight: 1.4)),
              if (subtitle != null) Text(subtitle, style: .new(color: muted, fontSize: 12, lineHeight: 1.5)),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  /// Win10 设置里的“+”入口：方形图标和说明文字作为同一个按键，而非两个焦点。
  Widget addItem(String label, VoidCallback? press, {String? id}) => block(
    WinCommandButton(
      key: ValueKey(id ?? label),
      semanticLabel: label,
      onPressed: press,
      style: const Style(width: '100%', padding: EdgeInsets.zero),
      child: Row(
        children: [
          Div(
            style: .new(bgColor: .new(dark ? 0xff494949 : 0xffcccccc)),
            child: const SizedBox.square(dimension: 40, child: Center(child: WinIcon(.add, size: 17))),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: .new(fontSize: 14))),
        ],
      ),
    ),
  );

  Widget item<T extends Object>({
    required T value,
    required String title,
    required Widget icon,
    required List<Widget> Function() content,
    String? description,
    String? detail,
  }) => WinExpander(
    key: ValueKey(value),
    title: title,
    description: description,
    detail: detail,
    leading: icon,
    showChevron: false,
    expanded: expanded == value,
    onChanged: (_) => expand(value),
    child: expanded == value ? group(content()) : const SizedBox.shrink(),
  );

  Widget commands(Map<String, VoidCallback?> buttons) => Div(
    style: .new(alignment: AlignmentDirectional.centerEnd, width: '100%'),
    child: Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [for (final entry in buttons.entries) button(entry.key, entry.value, bottom: 0)],
    ),
  );

  /// 只有显式保存才提交，校验失败时留在对话框里修改。
  Future<String?> ask(
    String title,
    String prompt, {
    String value = '',
    String accept = '保存',
    String? Function(String text)? validate,
  }) =>
      WinDialog.prompt(context, title: title, message: prompt, initialValue: value, accept: accept, validate: validate);

  Future<void> message(String title, String message) => WinMessageBox.show(context, title: title, message: message);
  Future<bool> confirm(String title, String message, {String accept = '确定'}) =>
      WinDialog.confirm(context, title: title, message: message, accept: accept, destructive: true);

  List<SettingPage> get _related => switch (page) {
    .display => [.advanced, .text, .night],
    .night || .advanced || .hdr => [.display, .battery, .power],
    .sound || .mixer => [.bluetooth, .microphone, .notifications],
    .power || .battery => [.display, .lock, .signin],
    .storage => [.apps, .backup, .recovery],
    .notifications || .focus => [.taskbar, .tray, .privacy],
    .mouse || .typing => [.language, .cursor, .text],
    .background || .themes || .colors || .icons || .lock => [.themes, .colors, .icons, .contrast, .display],
    .apps || .defaults || .startup || .features => [.apps, .features, .defaults, .startup],
    .date || .region || .language => [.date, .region, .language, .typing],
    .update || .security || .recovery || .backup => [.update, .security, .backup, .recovery, .about],
    _ => page.group.pages.where((e) => e != page).take(3).toList(),
  };

  Widget _rail() {
    final targets = _related.where((p) => p != page).toSet();
    return group([
      if (targets.isNotEmpty) ...[note('相关设置', bottom: 5), for (final target in targets) to(target, bottom: 2)],
      const SizedBox(height: 35),
      link('获取帮助', () => session.launch(.edge, page: 'help:${page.name}'), icon: .help, bottom: 3),
      link('提供反馈', _feedback, icon: .message, bottom: 3),
    ]);
  }

  Future<void> _feedback() async {
    final text = await ask('提供反馈', '这条反馈会写入示例桌面的“文档”，不会发送到网络。', accept: '保存');
    if (text == null || !mounted) return;
    final report = files.create(
      files.documents,
      kind: .text,
      name: files.unique(files.documents, '设置反馈.txt'),
      text: '${page.title}\r\n$text',
    );
    session.notice('反馈已保存', report.path, source: .settings);
  }

  List<Widget> _contents() => switch (page) {
    .display => display(),
    .night => night(),
    .hdr => hdr(),
    .advanced => advanced(),
    .sound => sound(),
    .mixer => mixer(),
    .notifications => notifications(),
    .focus => focus(),
    .power => power(),
    .battery => battery(),
    .storage => storage(),
    .tablet => tablet(),
    .multitask => multitask(),
    .project => project(),
    .share => share(),
    .clipboard => clipboard(),
    .remote => remote(),
    .about => about(),
    .bluetooth => bluetooth(),
    .printers => printers(),
    .mouse => mouse(),
    .typing => typing(),
    .autoplay => autoplay(),
    .phone => phone(),
    .network => network(),
    .wifi => wifi(),
    .flight => flight(),
    .vpn => vpn(),
    .networkUsage => networkUsage(),
    .wifiDetails => wifiDetails(),
    .background => background(),
    .colors => colors(),
    .themes => themes(),
    .lock => lock(),
    .icons => icons(),
    .start => start(),
    .taskbar => taskbar(),
    .tray => tray(),
    .apps => apps(),
    .features => features(),
    .defaults => defaults(),
    .startup => startup(),
    .account => account(),
    .signin => signin(),
    .date => date(),
    .region => region(),
    .language => language(),
    .text => text(),
    .cursor => cursor(),
    .magnifier => magnifier(),
    .contrast => contrast(),
    .narrator => narrator(),
    .permissions => permissions(),
    .indexing => indexing(),
    .privacy => privacy(),
    .location => access(.location),
    .camera => access(.camera),
    .microphone => access(.microphone),
    .update => updates(),
    .security => security(),
    .backup => backup(),
    .recovery => recovery(),
    .gamebar => gamebar(),
    .captures => captures(),
    .game => game(),
  };

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([device, device.wlan, files]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 860 * math.max(1, scale * .85);
          final main = Scroll(
            key: PageStorageKey(page),
            primary: false,

            children: [
              Padding(
                padding: const .fromLTRB(24, 4, 24, 40),
                child: Div(
                  style: .new(alignment: .topLeft, width: '100%'),
                  child: Div(
                    style: .new(maxWidth: page == .apps || page == .startup ? 680 : 490),
                    child: group([
                      ..._contents(),
                      if (!wide) ...[const SizedBox(height: 32), _rail()],
                    ]),
                  ),
                ),
              ),
            ],
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: main),
              if (wide)
                SizedBox(
                  width: 266,
                  child: Scroll(
                    primary: false,
                    children: [Padding(padding: const .fromLTRB(0, 0, 20, 32), child: _rail())],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
