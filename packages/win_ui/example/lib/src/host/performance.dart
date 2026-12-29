part of 'tasks.dart';

/// 本机只显示能实际采集的资源，不使用模拟系统的盘符、网卡型号和 GPU 读数。
enum _Resource {
  cpu('CPU', 0xff117dbb),
  memory('内存', 0xff8b12ae),
  disk('磁盘', 0xff4f9918),
  network('网络', 0xffa34b00);

  const _Resource(this.title, this.color);
  final String title;
  final int color;

  bool get rate => this == disk || this == network;

  double? primary(HostUsage point) => switch (this) {
    cpu => point.cpu,
    memory => point.ram,
    disk => point.diskRead,
    network => point.received,
  };

  double? secondary(HostUsage point) => switch (this) {
    disk => point.diskWrite,
    network => point.sent,
    _ => null,
  };
}

class const _Performance({
  required final _TasksState owner,
  required final HostFrame frame,
  required final _Resource resource,
  required final ValueChanged<_Resource> onChanged,
}) extends StatelessWidget {
  String _reading(_Resource id) {
    final point = frame.usage;
    if (!id.rate) return HostFormat.percent(id.primary(point));
    final first = id.primary(point);
    final second = id.secondary(point);
    return first == null || second == null ? '—' : HostFormat.rate(first + second);
  }

  String get _unit => switch (resource) {
    .cpu => '% 利用率',
    .memory => '% 物理内存使用率',
    .disk => '物理磁盘总吞吐量',
    .network => '物理网络适配器吞吐量',
  };

  Widget _label(String text, {double size = 12, bool muted = false}) => Text(
    text,
    style: .new(
      fontSize: size,
      lineHeight: 1.28,
      color: muted ? owner.muted : owner.ink,
      maxLines: 1,
      textOverflow: .ellipsis,
    ),
  );

  Widget _graph(_Resource id, {bool small = false}) {
    final samples = owner.monitor.series(id.primary);
    final secondary = id.rate ? owner.monitor.series(id.secondary) : null;
    var maximum = 100.0;
    if (id.rate) {
      maximum = 1024;
      for (final series in [samples, ?secondary]) {
        for (final rate in series) {
          if (rate.isFinite) {
            while (maximum < rate && maximum < 1e20) {
              maximum *= 2;
            }
          }
        }
      }
    }
    final color = owner.dark ? Color.lerp(.new(id.color), const .new(0xffffffff), .5)! : Color(id.color);
    final graph = WinHistoryChart(
      samples: samples,
      secondary: secondary,
      maximum: maximum,
      color: color,
      phase: owner.monitor.phase,
      showGrid: !small,
      semanticLabel: id.title,
      semanticValue: _reading(id),
    );
    if (small) return graph;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          children: [
            Expanded(child: _label(_unit, muted: true)),
            _label(id.rate ? HostFormat.rate(maximum) : '100%', muted: true),
          ],
        ),
        const SizedBox(height: 2),
        Expanded(child: graph),
        Row(
          children: [
            Expanded(child: _label('60 秒', muted: true)),
            _label('0', muted: true),
          ],
        ),
      ],
    );
  }

  Widget _sidebar(double scale) => WinScrollFrame(
    child: Scroll(
      primary: false,
      builder: (context, viewport) => Padding(padding: const .all(5), child: viewport),
      children: <Widget>[
        for (final id in _Resource.values)
          WinListItem(
            key: ValueKey('host-resource-${id.name}'),
            selected: resource == id,
            onTap: (_) => onChanged(id),
            leading: SizedBox(width: 64, height: 46 * scale, child: _graph(id, small: true)),
            title: _label(id.title, size: 15),
            subtitle: _label(_reading(id), muted: true),
            style: .new(minHeight: 65 * scale),
          ),
      ],
    ),
  );

  String _uptime() {
    final duration = Duration(milliseconds: frame.sample.uptimeMs);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${duration.inDays}:${two(duration.inHours % 24)}:${two(duration.inMinutes % 60)}:${two(duration.inSeconds % 60)}';
  }

  List<(String, String)> get _details {
    final sample = frame.sample;
    return switch (resource) {
      .cpu => [
        ('利用率', _reading(resource)),
        ('逻辑处理器', sample.cores.toString()),
        ('进程', sample.processes.length.toString()),
        ('正常运行时间', _uptime()),
      ],
      .memory => [
        ('使用中', HostFormat.bytes(sample.totalRam - sample.availableRam)),
        ('可用', HostFormat.bytes(sample.availableRam)),
        ('总计', HostFormat.bytes(sample.totalRam)),
      ],
      .disk => [('读取速度', HostFormat.rate(frame.usage.diskRead)), ('写入速度', HostFormat.rate(frame.usage.diskWrite))],
      .network => [('接收', HostFormat.rate(frame.usage.received)), ('发送', HostFormat.rate(frame.usage.sent))],
    };
  }

  Widget _detail(bool narrow, double height, double scale) {
    final compact = height < 230 * scale;
    return Padding(
      padding: .symmetric(horizontal: narrow ? 10 : 24, vertical: compact ? 4 : 15),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          if (!narrow && !compact) ...[_label(resource.title, size: 27), const SizedBox(height: 14)],
          Expanded(child: _graph(resource)),
          if (!compact)
            Padding(
              padding: const .only(top: 12),
              child: Wrap(
                spacing: 28,
                runSpacing: 6,
                children: [
                  for (final (key, value) in _details)
                    Column(
                      crossAxisAlignment: .start,
                      mainAxisSize: .min,
                      children: [_label(key, muted: true), _label(value, size: 18)],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      if (box.maxWidth < 570 * scale) {
        return Column(
          crossAxisAlignment: .stretch,
          children: [
            Row(
              children: [
                for (final id in _Resource.values)
                  Expanded(
                    child: WinCommandButton(
                      height: 20 * scale + 8,
                      selected: resource == id,
                      onPressed: () => onChanged(id),
                      child: _label(id.title),
                    ),
                  ),
              ],
            ),
            Expanded(child: _detail(true, box.maxHeight - 20 * scale - 8, scale)),
          ],
        );
      }
      return Row(
        children: [
          SizedBox(width: 200 * scale, child: _sidebar(scale)),
          Expanded(child: _detail(false, box.maxHeight, scale)),
        ],
      );
    },
  );
}
