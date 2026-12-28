import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/session.dart';
import 'store.dart';

typedef _Decisions = Map<Entry, FileChoice>;

/// 所有交互式文件传送的唯一确认入口。无冲突时同步写入，不显示虚假的进度动画。
abstract final class FileDelivery {
  static Future<List<Entry>?> run(BuildContext context, DesktopSession session, FileTransfer Function() prepare) async {
    final plan = session.attempt(prepare);
    if (plan == null) return null;
    if (plan.conflicts.isEmpty) return session.attempt(() => plan.apply(.keepBoth));
    final result = await WinDialog.show<_Decisions>(context, width: 542, builder: (_) => _Conflicts(plan: plan));
    if (!context.mounted || result == null) return null;
    return session.attempt(() => plan.apply(.skip, choices: result));
  }
}

/// 主对话框提供整批替换、跳过或逐个比较。比较模式中两侧都选表示保留两份。
class const _Conflicts({required final FileTransfer plan}) extends StatefulWidget {
  @override
  State<_Conflicts> createState() => _ConflictsState();
}

class _ConflictsState extends State<_Conflicts> {
  FileTransfer get plan => widget.plan;
  late final collisions = plan.conflicts;
  late final canReplace = collisions.every((e) => e.canReplace);
  bool compare = false;
  final Set<Entry> incoming = {}, existing = {};

  void _finish(FileChoice choice) => Navigator.pop(context, {for (final pair in collisions) pair.source: choice});

  void _commit() => Navigator.pop(context, {
    for (final pair in collisions)
      pair.source: !incoming.contains(pair.source)
          ? FileChoice.skip
          : existing.contains(pair.source)
          ? FileChoice.keepBoth
          : FileChoice.replace,
  });

  void _compare() => setState(() {
    if (existing.isEmpty && incoming.isEmpty) existing.addAll(collisions.map((e) => e.source));
    compare = true;
  });

  Color get _blue => Color(ThemeModeProvider.isDark(context) ? 0xff93d6ff : 0xff003399);

  Widget _summary() {
    final parents = plan.sources.map((e) => e.parent?.name).toSet();
    final from = parents.length == 1 ? parents.single : '多个位置';
    final title = collisions.length == 1
        ? '目标已包含一个名为“${collisions.single.target.name}”的项目'
        : '目标已包含 ${collisions.length} 个同名项目';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('正在将 ${plan.sources.length} 个项目从 $from ${plan.move ? "移动" : "复制"}到 ${plan.destination.name}'),
        const SizedBox(height: 14),
        Text(title, style: .new(fontSize: 18, lineHeight: 1.35, color: _blue)),
        const SizedBox(height: 13),
        WinCommandLink(
          key: const ValueKey('conflict-replace'),
          title: '替换目标中的文件(R)',
          note: canReplace ? null : '目标只读、受保护或类型不同，不能直接替换。',
          leading: const WinIcon(.check, color: Color(0xff43932a), size: 19),
          onPressed: canReplace ? () => _finish(.replace) : null,
        ),
        WinCommandLink(
          key: const ValueKey('conflict-skip'),
          title: '跳过这些文件(S)',
          leading: const WinIcon(.forward, color: Color(0xff287bc5), size: 19),
          onPressed: () => _finish(.skip),
        ),
        WinCommandLink(
          key: const ValueKey('conflict-compare'),
          title: '让我决定每个文件(L)',
          note: '比较文件信息，或同时保留两个版本。',
          leading: const WinIcon(.details, color: Color(0xff287bc5), size: 19),
          onPressed: _compare,
        ),
      ],
    );
  }

  Widget _side(FileCollision pair, {required bool source}) {
    final item = source ? pair.source : pair.target;
    final selection = source ? incoming : existing;
    final enabled = source || pair.canReplace;
    final selected = selection.contains(pair.source);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WinCheckbox(
            key: ValueKey('conflict-${source ? "src" : "dst"}-${pair.source.id}'),
            label: source ? '源文件' : '目标文件',
            value: selected,
            disabled: !enabled,
            onChanged: (v) => setState(() => v ? selection.add(pair.source) : selection.remove(pair.source)),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              ShellIcon.entry(item, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(item.name, style: .new(maxLines: 2, textOverflow: .ellipsis)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(item.parent?.path ?? '位置已更改', style: .new(maxLines: 2, textOverflow: .ellipsis)),
          Text('${FileStore.formatBytes(item.bytes)}  ·  ${item.timeText}', style: .new(fontSize: 12)),
          if (!enabled) const Text('此项目不能替换。'),
        ],
      ),
    );
  }

  Widget _pair(FileCollision pair) => LayoutBuilder(
    builder: (context, constraints) {
      final left = _side(pair, source: true), right = _side(pair, source: false);
      if (constraints.maxWidth < MediaQuery.textScalerOf(context).scale(368)) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, right]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          const SizedBox(width: 20),
          Expanded(child: right),
        ],
      );
    },
  );

  Widget _details() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('选择要保留的文件', style: .new(fontSize: 18, color: _blue)),
      const SizedBox(height: 6),
      const Text('如果两个文件都选中，复制或移动的文件将在名称后添加编号。'),
      const SizedBox(height: 12),
      for (final pair in collisions) ...[
        const Div(
          style: .new(bgColor: .new(0x55888888)),
          child: SizedBox(height: 1),
        ),
        _pair(pair),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final valid = collisions.every((e) => incoming.contains(e.source) || existing.contains(e.source));
    return CallbackShortcuts(
      bindings: {
        if (!compare) ...{
          if (canReplace) const SingleActivator(LogicalKeyboardKey.keyR): () => _finish(.replace),
          const SingleActivator(LogicalKeyboardKey.keyS): () => _finish(.skip),
          const SingleActivator(LogicalKeyboardKey.keyL): _compare,
        },
      },
      child: WinDialog(
        icon: const ShellIcon('folder', size: 16),
        title: compare ? '文件冲突' : '替换或跳过文件',
        actions: [
          if (compare) ...[
            WinButton(onTap: (_) => setState(() => compare = false), child: '返回'),
            WinButton(key: const ValueKey('conflict-accept'), disabled: !valid, onTap: (_) => _commit(), child: '继续'),
          ],
          WinButton(autofocus: true, onTap: (_) => Navigator.pop(context), child: '取消'),
        ],
        child: compare ? _details() : _summary(),
      ),
    );
  }
}
