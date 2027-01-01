import 'dart:async';

import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 模拟本地传输。在确认继续后才启动定时器，完成、暂停或离开页面时释放。
class ProgressExample extends StatefulWidget {
  const ProgressExample({super.key});

  @override
  State<ProgressExample> createState() => _ProgressExampleState();
}

class _ProgressExampleState extends State<ProgressExample> {
  Timer? _timer;
  int _sent = 42;
  bool _scanning = false;
  bool get _running => _timer?.isActive == true;

  void _toggle() {
    setState(() {
      if (_running) {
        _timer!.cancel();
        return;
      }
      if (_sent == 100) _sent = 0;
      _timer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
        setState(() {
          _sent += 2;
          if (_sent == 100) timer.cancel();
        });
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finished = _sent == 100;
    final muted = Div.of(context).textColor.withValues(alpha: .65);
    return MyCard(
      title: '文件传输',
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 16,
        children: [
          Row(
            children: [
              Div(
                semantics: .new(mergeDescendants: true, label: '传输进度'),
                child: Progress.circle(
                  value: _sent.toDouble(),
                  contentBuilder: (_, _) => Icon(finished ? Icons.check : Icons.file_upload, size: 20),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    const Text('旅行相册.zip', style: .new(fontSize: 16, fontWeight: .w600)),
                    Text(
                      finished
                          ? '传输完成'
                          : _running
                          ? '正在上传'
                          : '已暂停',
                      style: .new(color: muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('transfer'),
                icon: finished
                    ? Icons.refresh
                    : _running
                    ? Icons.pause
                    : Icons.play_arrow,
                tooltip: finished
                    ? '重新上传'
                    : _running
                    ? '暂停'
                    : '继续',
                onTap: (_) => _toggle(),
              ),
            ],
          ),
          Progress(
            value: _sent.toDouble(),
            buffer: (_sent + 20).toDouble(),
            contentBuilder: (_, data) => Text('${data.percentage.round()}%', style: .new(direction: .ltr)),
          ),
          const Divider(),
          MergeSemantics(
            child: ListTile(
              style: const Style(padding: .zero),
              title: '检查文件',
              subtitle: _scanning ? '正在读取目录' : '总量未知时显示加载动画',
              trailing: Switch(key: const Key('scan'), onChanged: (value) => setState(() => _scanning = value)),
            ),
          ),
          if (_scanning)
            const Row(
              spacing: 16,
              children: [
                Div(
                  semantics: .new(mergeDescendants: true, label: '扫描中'),
                  child: Progress.circle(),
                ),
                Expanded(child: Progress()),
              ],
            ),
        ],
      ),
    );
  }
}
