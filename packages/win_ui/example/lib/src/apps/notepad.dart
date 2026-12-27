import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../desktop/clock.dart';
import '../desktop/session.dart';
import '../explorer/app.dart';
import '../files/store.dart';
import 'document.dart';

part 'notepad_commands.dart';
part 'notepad_dialogs.dart';

/// 多文档窗口各自拥有独立的编辑区；读写只通过桌面会话的虚拟文件系统。
class const NotepadApp({super.key, required final DesktopSession session, required final AppInstance instance})
    extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) => WindowContent(
    title: _title(instance.file, false),
    child: NotepadApp(session: session, instance: instance),
  );

  static String _title(Entry? file, bool dirty) => "${dirty ? '*' : ''}${file?.name ?? '无标题'} - 记事本";

  @override
  State<NotepadApp> createState() => _PadState();
}

class _PadState extends State<NotepadApp> {
  AppInstance get instance => widget.instance;
  WinWindow get window => instance.window;
  DesktopSession get session => widget.session;
  FileStore get files => session.files;
  Entry? get file => instance.file;
  bool get alive => mounted && !window.closed;
  bool get preview => file != null && file!.kind != .text;
  late PlainText source;
  final editor = GlobalKey<InputState>();
  ValueNotifier<String>? _model;
  final _focus = FocusNode(debugLabel: '记事本正文');
  final search = PadSearch();
  bool wordWrap = false, status = true, busy = false;
  int zoom = 100;
  String family = 'Consolas';
  double fontSize = 16;
  bool bold = false, italic = false;
  final location = ValueNotifier<(int, int)>((1, 1));
  final menu = ValueNotifier((undo: false, redo: false, selected: false, empty: true));
  String get content => editor.currentState?.text ?? source.text;
  bool get dirty => content != source.text;
  bool get dark => session.prefs.dark;

  @override
  void initState() {
    super.initState();
    _bind();
    instance.mayClose = _close;
    instance.preparePower = _preparePower;
    files.addListener(_diskChanged);
  }

  /// 新文档分配新编辑身份，避免撤销或延迟返回的剪贴板写进下一份文档。
  void _bind() {
    source = PlainText(file?.text ?? '');
    final previous = _model;
    final model = _model = ValueNotifier(source.text);
    menu.value = (undo: false, redo: false, selected: false, empty: source.text.isEmpty);
    location.value = (1, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      previous?.dispose();
      if (!alive || model != _model) return;
      final field = editor.currentState!;
      field.setSelection(const TextSelection.collapsed(offset: 0));
      field.editingValue.addListener(_observe);
      _observe();
      if (window.active) _focus.requestFocus();
    });
  }

  void _observe() {
    final field = editor.currentState;
    if (!alive || field == null) return;
    final text = field.text;
    location.value = source.position(text, field.selection.extentOffset);
    menu.value = (
      undo: field.canUndo,
      redo: field.canRedo,
      selected: !field.selection.isCollapsed,
      empty: text.isEmpty,
    );
    window.title = NotepadApp._title(file, text != source.text);
  }

  /// 重命名、移动只改变标题。外部修改要等用户决定是否覆盖，不能偷偷替换草稿。
  void _diskChanged() {
    if (!alive || file == null) return;
    window.title = NotepadApp._title(file, dirty);
    setState(() {});
  }

  @override
  void dispose() {
    files.removeListener(_diskChanged);
    instance.mayClose = null;
    instance.preparePower = null;
    menu.dispose();
    location.dispose();
    _focus.dispose();
    _model?.dispose();
    super.dispose();
  }

  bool _close() {
    if (busy) return false;
    if (!dirty) return true;
    window.activate();
    _run(() async {
      if (await _confirm() && alive) window.close(force: true);
    });
    return false;
  }

  Future<bool> _preparePower() async {
    if (busy) return false;
    if (!dirty) return true;
    window.activate();
    busy = true;
    try {
      return await _confirm();
    } finally {
      busy = false;
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy || !alive) return;
    busy = true;
    try {
      await action();
    } finally {
      busy = false;
      if (alive && window.active) _focus.requestFocus();
    }
  }

  Future<bool> _confirm() async {
    if (!dirty) return true;
    final choice = await WinDialog.show<bool>(
      context,
      width: 440,
      builder: (ctx) => WinDialog(
        title: '记事本',
        actions: [
          WinButton(
            key: const ValueKey('note-keep'),
            autofocus: true,
            primary: true,
            onTap: (_) => Navigator.pop(ctx, true),
            child: '保存(S)',
          ),
          WinButton(key: const ValueKey('note-discard'), onTap: (_) => Navigator.pop(ctx, false), child: '不保存(N)'),
          WinButton(key: const ValueKey('note-cancel'), onTap: (_) => Navigator.pop(ctx), child: '取消'),
        ],
        child: Text(
          '你想将更改保存到 ${file?.name ?? '无标题'} 吗？',
          style: TextStyle(fontSize: 16, height: 1.45, color: Color(dark ? 0xff86cbff : 0xff003399)),
        ),
      ),
    );
    if (!alive || choice == null) return false;
    return !choice || await _save();
  }

  Future<void> _switch({required bool open}) async {
    if (!await _confirm() || !mounted || window.closed) return;
    Entry? next;
    if (open) {
      next = await VirtualFileDialog.open(context, start: _start, filter: .text);
      if (next == null || !alive || !files.available(next)) return;
      if (next.kind != .text) {
        session.openEntry(next);
        return;
      }
      files.visit(next);
    }
    editor.currentState?.editingValue.removeListener(_observe);
    instance.file = next;
    setState(_bind);
    window.title = NotepadApp._title(next, false);
  }

  Entry? get _start {
    final parent = file?.restoreTo ?? file?.parent;
    return parent != null && files.available(parent) ? parent : null;
  }

  /// 以最初读取的字节对应文本作为覆盖依据，时间戳相同也不能丢失另一窗口的新版本。
  Future<bool> _save({bool asCopy = false}) async {
    final text = content;
    final encoded = source.encode(text);
    Entry? target = file;
    if (!asCopy && target != null && !preview && !target.readOnly && !target.protected && files.available(target)) {
      if (target.text != source.original && target.text != encoded) {
        final observed = target.text;
        final overwrite = await WinDialog.confirm(
          context,
          title: '记事本',
          message: '${target.name} 已在其他位置修改。要用此窗口的内容替换吗？',
          accept: '替换',
          destructive: true,
        );
        if (!overwrite || !alive) return false;
        if (!files.available(target) || target.text != observed || content != text) {
          await _alert('文件或编辑内容又发生了变化。没有覆盖任何内容，请重新保存。');
          return false;
        }
      }
      try {
        if (target.text != encoded) files.save(target, encoded);
      } on FileProblem catch (e) {
        await _alert(e.message);
        return false;
      }
    } else {
      final name = target == null
          ? '无标题.txt'
          : preview || target.readOnly || target.protected
          ? '${target.stem} - 副本.txt'
          : target.name;
      target = await VirtualFileDialog.saveText(context, encoded, start: _start, name: name);
      if (target == null || !alive) return false;
    }
    instance.file = target;
    source = PlainText(encoded);
    files.visit(target);
    _observe();
    setState(() {});
    return !dirty;
  }

  Future<void> _alert(String text) => WinDialog.alert(context, title: '记事本', message: text);

  void update(VoidCallback callback) {
    if (alive) setState(callback);
  }

  @override
  Widget build(BuildContext context) {
    DesktopSession.of(context);
    final active = WinWindow.of(context).active;
    final scale = MediaQuery.textScalerOf(context);
    final height = MediaQuery.sizeOf(context).height;
    final message = preview
        ? '只读 · ${file!.type}'
        : file == null
        ? null
        : !files.available(file!)
        ? '文件已移除 · 请另存为'
        : file!.text != source.original
        ? '磁盘上的文件已更改'
        : file!.readOnly || file!.protected
        ? '只读 · 保存时将另存为'
        : null;
    return Focus(
      skipTraversal: true,
      onKeyEvent: _key,
      child: ColoredBox(
        color: Color(dark ? 0xff292929 : 0xffffffff),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (height >= 90)
              SizedBox(
                height: math.max(20, scale.scale(12) * 1.3 + 4),
                child: ValueListenableBuilder(
                  valueListenable: menu,
                  builder: (context, _, _) => WinMenuBar(compact: true, globalShortcuts: active, items: _menus()),
                ),
              ),
            Expanded(
              child: WinTextEditor(
                key: editor,
                focusNode: _focus,
                modelValue: _model,
                readOnly: preview,
                wordWrap: wordWrap,
                style: Style(
                  fontFamily: family,
                  fontSize: fontSize * zoom / 100,
                  fontWeight: bold ? .w700 : .w400,
                  fontStyle: italic ? FontStyle.italic : FontStyle.normal,
                ),
              ),
            ),
            if (status && height >= 120)
              WinStatusBar(
                key: const ValueKey('note-status'),
                message: message == null ? null : Text(message),
                parts: [
                  WinStatusPart(
                    140,
                    ValueListenableBuilder(
                      valueListenable: location,
                      builder: (context, p, _) => Text('第 ${p.$1} 行，第 ${p.$2} 列', key: const ValueKey('note-position')),
                    ),
                  ),
                  WinStatusPart(50, Text('$zoom%')),
                  WinStatusPart(120, Text(source.windows ? 'Windows (CRLF)' : 'Unix (LF)')),
                  const WinStatusPart(120, Text('UTF-8')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
