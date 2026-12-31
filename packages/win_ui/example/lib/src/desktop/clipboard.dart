import 'dart:async';

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../files/store.dart';
import 'catalog.dart';
import 'session.dart';
import 'shell_button.dart';

/// Win+V 面板。只展示示例内的文件复制操作，不连接宿主的系统剪贴板。
class DesktopClipboard extends StatefulWidget {
  const DesktopClipboard({super.key});

  @override
  State<DesktopClipboard> createState() => _DesktopClipboardState();
}

class _DesktopClipboardState extends State<DesktopClipboard> {
  late DesktopSession session;
  FileStore get files => session.files;
  Color get ink => session.prefs.shellInk;
  final _scroll = GlobalKey<ScrollState>();
  static const _extent = 84.0;
  int _current = 0;

  /// 复制历史不保留剪切意图。用目标窗口自己的命令执行，面板收起后冲突对话框仍由窗口持有。
  void _choose(int id, {bool copyOnly = false}) {
    if (!mounted || session.panel.value != .clipboard) return;
    final clip = files.clips.visible.where((c) => c.id == id).firstOrNull;
    if (clip == null) return;
    final destination = copyOnly ? null : session.pasteTarget;
    files.copy(clip.entries);
    session.dismiss();
    if (destination != null) unawaited(destination.paste());
  }

  void _clear() => files.clearClipboard(includeHistory: true, keepPinned: true);

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return .ignored;
    final clips = files.clips.visible.toList();
    if (clips.isEmpty) return .ignored;
    final index = _current.clamp(0, clips.length - 1);
    final next = switch (e.logicalKey) {
      .arrowUp => index - 1,
      .arrowDown => index + 1,
      .home => 0,
      .end => clips.length - 1,
      _ => null,
    };
    if (next != null) {
      node.requestFocus();
      setState(() => _current = next.clamp(0, clips.length - 1));
      if (_scroll.currentState != null) {
        final pos = _scroll.currentState!;
        final top = _current * _extent;
        final end = top + _extent - pos.viewportDimension;
        if (top < pos.offset || end > pos.offset) {
          pos.jumpTo((top < pos.offset ? top : end).clamp(0, pos.maxScrollExtent));
        }
      }
    } else if (node.hasPrimaryFocus && e is KeyDownEvent && (e.logicalKey == .enter || e.logicalKey == .numpadEnter)) {
      _choose(clips[index].id);
    } else if (node.hasPrimaryFocus && e is KeyDownEvent && e.logicalKey == .delete) {
      files.clips.remove(clips[index].id);
    } else {
      return .ignored;
    }
    return .handled;
  }

  List<MenuItem> _commands(FileClip clip) => [
    MenuItem(title: '仅复制', leading: const WinIcon(.copy), onPressed: () => _choose(clip.id, copyOnly: true)),
    MenuItem(
      title: clip.pinned ? '取消固定' : '固定',
      leading: WinIcon(clip.pinned ? .unpin : .pin),
      disabled: !clip.pinned && !files.clips.canPin,
      onPressed: () => files.clips.togglePin(clip.id),
    ),
    MenuItem(title: '删除', leading: const WinIcon(.delete), onPressed: () => files.clips.remove(clip.id)),
  ];

  Widget _item(FileClip clip, bool selected) {
    final first = clip.entries.first;
    final single = clip.entries.length == 1;
    final name = single ? first.name : '${clip.entries.length} 个项目';
    final source = single ? first.parent?.path ?? first.type : clip.entries.map((e) => e.name).join('、');
    final dark = session.prefs.useDarkShell;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 3, 12, 5),
      child: WinContextMenu(
        key: ValueKey('clip-${clip.id}'),
        getItems: () => _commands(clip),
        child: Div(
          style: .new(
            bgColor: dark ? ink.withValues(alpha: .095) : const Color(0xd9ffffff),
            border: .all(
              borderColor: ink.withValues(alpha: selected ? .70 : .18),
              borderWidth: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: ShellButton(
                  height: _extent,
                  label: clip.pinned ? '$name，已固定' : name,
                  onPressed: () => _choose(clip.id),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      ShellIcon.entry(first, size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              name,
                              style: .new(fontWeight: .w600, maxLines: 1, textOverflow: .ellipsis),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              source,
                              style: .new(
                                fontSize: 12,
                                color: ink.withValues(alpha: .77),
                                maxLines: 1,
                                textOverflow: .ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                children: [
                  WinMenuButton(
                    key: ValueKey('clip-options-${clip.id}'),
                    tooltip: '查看更多',
                    width: 36,
                    height: 32,
                    getItems: () => _commands(clip),
                    child: const WinIcon(.more),
                  ),
                  if (clip.pinned)
                    ShellButton(
                      width: 36,
                      height: 32,
                      tooltip: '取消固定',
                      onPressed: () => files.clips.togglePin(clip.id),
                      child: const Center(child: WinIcon(.pin, size: 13)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty() {
    final enabled = files.historyEnabled;
    return Center(
      child: Scroll(
        children: [
          Padding(
            padding: const .symmetric(horizontal: 26, vertical: 12),
            child: Column(
              mainAxisSize: .min,
              children: [
                const WinIcon(.paste, size: 45),
                const SizedBox(height: 20),
                Text(enabled ? '剪贴板为空' : '无法显示历史记录', style: .new(fontSize: 18, fontWeight: .w600)),
                const SizedBox(height: 9),
                Text(
                  enabled ? '在桌面或文件资源管理器中按 Ctrl + C 复制文件，再按 Win + V 查看。' : '开启剪贴板历史记录，保存并重复使用在示例桌面中复制的文件。',
                  style: .new(fontSize: 13, color: ink.withValues(alpha: .82), textAlign: .center),
                ),
                if (!enabled) ...[
                  const SizedBox(height: 18),
                  WinButton(
                    key: const ValueKey('enable-clips'),
                    primary: true,
                    onTap: (_) => files.historyEnabled = true,
                    child: '开启',
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contents() {
    final clips = files.clips.visible.toList();
    final target = session.pasteTarget;
    final index = clips.isEmpty ? 0 : _current.clamp(0, clips.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 8, 8, 5),
          child: Row(
            children: [
              const Expanded(
                child: Text('剪贴板', style: .new(fontSize: 18, fontWeight: .w600)),
              ),
              if (clips.any((c) => !c.pinned))
                ShellButton(
                  key: const ValueKey('clear-clips'),
                  width: 92,
                  tooltip: '清除除固定项以外的所有项目',
                  onPressed: _clear,
                  child: const Center(child: Text('全部清除', style: .new(fontSize: 13))),
                ),
              ShellButton(
                width: 36,
                tooltip: '剪贴板设置',
                onPressed: () => session.launch(.settings, page: 'clipboard'),
                child: const Center(child: WinIcon(.settings)),
              ),
            ],
          ),
        ),
        if (clips.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 0, 14, 7),
            child: Text(
              target == null ? '选择项目复制到示例剪贴板' : '选择项目粘贴到“${target.folder.name}”',
              style: .new(color: ink.withValues(alpha: .76), fontSize: 12, maxLines: 1, textOverflow: .ellipsis),
            ),
          ),
        Expanded(
          child: clips.isEmpty
              ? _empty()
              : WinScrollFrame(
                  child: Scroll(
                    key: _scroll,
                    children: [
                      VirtualList.builder(
                        itemExtent: _extent,
                        itemCount: clips.length,
                        itemBuilder: (_, i) => _item(clips[i], i == index),
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 7),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    final prefs = session.prefs;
    return ThemeModeProvider(
      data: ThemeModeData(brightness: prefs.useDarkShell ? .dark : .light),
      child: WinFlyoutSurface(
        key: const ValueKey('panel-clipboard'),
        dark: prefs.useDarkShell,
        color: prefs.shellTint,
        translucent: prefs.transparency,
        child: Focus(
          autofocus: true,
          onKeyEvent: _key,
          child: ListenableBuilder(
            listenable: Listenable.merge([files, session.windows]),
            builder: (_, _) => _contents(),
          ),
        ),
      ),
    );
  }
}
