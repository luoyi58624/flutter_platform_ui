import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../desktop/catalog.dart';
import '../desktop/session.dart';
import '../explorer/app.dart';

/// 开始按钮的「运行」和任务管理器的「新建任务」共用同一个会话内启动框。
class const RunApp({super.key, required final DesktopSession session, required final AppInstance instance})
    extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) => WindowContent(
    child: RunApp(session: session, instance: instance),
    title: instance.route.value == 'new-task' ? '新建任务' : '运行',
    titleBar: const WinTitleBarStyle(showMinMax: false),
  );

  @override
  State<RunApp> createState() => _RunState();
}

class _RunState extends State<RunApp> {
  DesktopSession get session => widget.session;
  AppInstance get task => widget.instance;
  bool get newTask => task.route.value == 'new-task';
  late final command = ValueNotifier(session.prefs.keepSearchHistory ? session.runHistory.firstOrNull ?? '' : '');
  final input = GlobalKey<WinSearchBoxState<String>>();
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    task.route.addListener(_redirect);
    _returnFocus();
  }

  void _redirect() {
    task.window.title = newTask ? '新建任务' : '运行';
    setState(() {});
    _returnFocus();
  }

  /// 路由弹出与 IME 的默认完成动作可能在同一帧释放焦点；等编辑区重新可见后再全选。
  void _returnFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && task.window.active) input.currentState?.requestFocus(selectAll: true);
    });
  }

  @override
  void dispose() {
    task.route.removeListener(_redirect);
    command.dispose();
    super.dispose();
  }

  List<SelectOption<String>> _suggestions(String value) {
    if (!session.prefs.keepSearchHistory) return const [];
    final query = value.trim().toLowerCase();
    return [
      for (final item in session.runHistory)
        if (query.isEmpty || item.toLowerCase().startsWith(query) && item.toLowerCase() != query)
          SelectOption(value: item),
    ];
  }

  Future<void> _run() async {
    final value = command.value.trim();
    if (_pending || value.isEmpty || task.window.closed) return;
    input.currentState?.close();
    if (session.execute(value)) {
      task.window.close();
      return;
    }
    _pending = true;
    try {
      await WinDialog.alert(context, title: '运行', message: '此示例桌面找不到“$value”。请检查名称或虚拟路径，然后重试。');
      _returnFocus();
    } finally {
      _pending = false;
    }
  }

  Future<void> _browse() async {
    if (_pending) return;
    _pending = true;
    try {
      input.currentState?.close();
      final fs = session.files;
      final item = await VirtualFileDialog.open(
        context,
        filter: .programs,
        title: '浏览',
        start: fs.resolve(r'C:\Windows\System32') ?? fs.system,
      );
      if (!mounted || task.window.closed) return;
      if (item != null) command.value = item.path.contains(' ') ? '"${item.path}"' : item.path;
      _returnFocus();
    } finally {
      _pending = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = DesktopSession.of(context).prefs;
    final dark = prefs.dark;
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final narrow = MediaQuery.sizeOf(context).width < 360 || scale > 1.35;
    final instruction = newTask ? '请输入程序、文件夹或文档的名称，任务管理器将为你打开它。' : '输入名称后，示例桌面将为你打开相应的程序、文件夹、文档或设置。';
    final edit = WinSearchBox<String>(
      key: input,
      historyMode: true,
      modelValue: command,
      placeholder: '',
      suggestions: _suggestions,
      onSubmitted: (_) => _run(),
    );
    return Focus(
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (const Shortcut(.escape).matches(event)) {
          task.window.close();
        } else if (const Shortcut(.keyB, alt: true).matches(event)) {
          _browse();
        } else if (const Shortcut(.keyO, alt: true).matches(event)) {
          _returnFocus();
          input.currentState?.requestFocus(selectAll: true);
        } else {
          return .ignored;
        }
        return .handled;
      },
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: 13, height: 1.35, color: prefs.foreground),
        child: ColoredBox(
          color: Color(dark ? 0xff292929 : 0xffffffff),
          child: LayoutBuilder(
            builder: (context, box) {
              final actions = ColoredBox(
                color: Color(dark ? 0xff202020 : 0xfff0f0f0),
                child: Padding(
                  padding: narrow ? const EdgeInsets.all(8) : const EdgeInsets.fromLTRB(14, 13, 14, 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (final (i, button) in <Widget>[
                        ValueListenableBuilder(
                          valueListenable: command,
                          builder: (context, text, _) => WinButton(
                            key: const ValueKey('run-ok'),
                            primary: true,
                            disabled: text.trim().isEmpty,
                            onTap: (_) => _run(),
                            child: '确定',
                          ),
                        ),
                        WinButton(key: const ValueKey('run-cancel'), onTap: (_) => task.window.close(), child: '取消'),
                        WinButton(
                          key: const ValueKey('run-browse'),
                          onTap: (_) => _browse(),
                          child: narrow ? '浏览' : '浏览(B)…',
                        ),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(width: 7),
                        Flexible(
                          child: SizedBox(width: math.max(82, 82 * scale), child: button),
                        ),
                      ],
                    ],
                  ),
                ),
              );
              final body = Padding(
                padding: EdgeInsets.fromLTRB(narrow ? 10 : 16, narrow ? 8 : 17, narrow ? 10 : 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!narrow) ...[
                      Row(
                        children: [
                          DeskApp.run.icon(32),
                          const SizedBox(width: 15),
                          Expanded(child: Text(instruction)),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                    Row(
                      children: [
                        SizedBox(width: narrow ? 68 : 64 * scale, child: Text(narrow ? '打开:' : '打开(O):')),
                        Expanded(child: edit),
                      ],
                    ),
                    if (narrow && box.maxHeight > 66 * scale) ...[
                      const SizedBox(height: 9),
                      Text(
                        box.maxHeight < 132 * scale ? '仅在示例桌面内打开' : instruction,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              );
              if (box.maxHeight < 56 * scale + 22) {
                return SingleChildScrollView(child: Column(children: [body, actions]));
              }
              return Column(
                children: [
                  Expanded(child: SingleChildScrollView(child: body)),
                  actions,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
