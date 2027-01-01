import 'package:core_widgets/cores.dart' show SelectionArea;
import 'package:win_example/src/ui.dart';

import '../desktop/session.dart';
import 'console.dart';

/// 经典控制台外壳。输出只读，命令保存在本窗口，文件模型与资源管理器共享。
class const TerminalApp({super.key, required final AppInstance task, required final VirtualConsole console})
    extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) => WindowContent(
    child: TerminalApp(
      task: instance,
      console: VirtualConsole(session, start: instance.file),
    ),
  );

  @override
  State<TerminalApp> createState() => _TerminalState();
}

class _TerminalState extends State<TerminalApp> {
  VirtualConsole get model => widget.console;
  final _focus = FocusNode(debugLabel: '命令行');
  final _input = GlobalKey<InputState>();
  final _selection = SelectionController();
  final _scroll = GlobalKey<ScrollState>();
  static const _colors = [
    0xff0c0c0c,
    0xff0037da,
    0xff13a10e,
    0xff3a96dd,
    0xffc50f1f,
    0xff881798,
    0xffc19c00,
    0xffcccccc,
    0xff767676,
    0xff3b78ff,
    0xff16c60c,
    0xff61d6d6,
    0xffe74856,
    0xffb4009e,
    0xfff9f1a5,
    0xfff2f2f2,
  ];

  @override
  void initState() {
    super.initState();
    model.fs.addListener(_folderChanged);
    _afterCommand();
  }

  void _folderChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    model.fs.removeListener(_folderChanged);
    _focus.dispose();
    _selection.dispose();
    super.dispose();
  }

  /// 输出更新和菜单退出后再滚到最后一行。START 打开的新窗口必须保留前台焦点。
  void _afterCommand() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.task.window.closed) return;
      _scroll.currentState?.scrollToEnd();
      if (widget.task.window.active) _focus.requestFocus();
    });
  }

  void _send(String text, {bool interrupt = false}) {
    _selection.clear();
    if (interrupt) {
      model.interrupt(text);
    } else if (model.submit(text)) {
      widget.task.window.close();
      return;
    }
    widget.task.window.title = model.title;
    widget.task.file = model.folder;
    setState(() {});
    _afterCommand();
  }

  List<MenuItem> _edit() {
    final chosen = _selection.hasSelection;
    final input = _input.currentState;
    return [
      MenuItem(
        title: '复制',
        disabled: !chosen && (input == null || input.selection.isCollapsed),
        onPressed: () {
          if (chosen) {
            _selection.copy();
          } else {
            input?.copySelection();
          }
        },
      ),
      MenuItem(
        title: '粘贴',
        onPressed: () {
          _selection.clear();
          _focus.requestFocus();
          input?.pasteText();
          _afterCommand();
        },
      ),
      MenuItem(title: '全选输出', disabled: model.transcript.isEmpty, onPressed: _selection.selectAll),
      MenuItem(title: '清屏', onPressed: () => _send('cls')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ink = Color(_colors[model.color & 15]);
    final output = model.transcript;
    return Div(
      style: .new(bgColor: .new(_colors[model.color >> 4])),
      child: ContextMenu(
        getMenus: _edit,
        child: Div(
          event: .new(
            behavior: .translucent,
            onTap: (_) {
              if (!_selection.hasSelection) _focus.requestFocus();
            },
          ),
          child: WinScrollFrame(
            fixedTracks: const {Axis.vertical},
            verticalStep: 20,
            child: KeyedSubtree(
              key: const ValueKey('terminal-viewport'),
              child: Scroll(
                primary: false,
                key: _scroll,

                children: [
                  Padding(
                    padding: const .fromLTRB(4, 1, 4, 3),
                    child: Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        if (output.isNotEmpty)
                          SelectionArea(
                            controller: _selection,
                            contextMenuEnabled: false,
                            child: Text(
                              output,
                              style: .new(fontSize: 16, lineHeight: 1.25, color: ink, userSelect: .text),
                            ),
                          ),
                        WinCommandLine(
                          key: _input,
                          prompt: model.prompt,
                          color: ink,
                          autofocus: true,
                          focusNode: _focus,
                          maxLength: 2048,
                          onCommand: _send,
                          onInterrupt: (line) => _send(line, interrupt: true),
                          complete: model.complete,
                        ),
                      ],
                    ),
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
