part of 'resources.dart';

enum _ChartSize {
  small('小型', 60),
  normal('中型', 101),
  large('大型', 164);

  const _ChartSize(this.title, this.height);
  final String title;
  final double height;
}

class const _Trace(
  final String title,
  final List<double> values, {
  final List<double>? secondary,
  final double maximum = 100,
  final String unit = '%',
});

/// 图表与表格使用同一时间轴。图表栏自带滚动条，改变尺寸、暂停或折叠不会清空一分钟的历史。
extension _ResourceCharts on _ResourcesState {
  Widget? _summary(MonitorSection part) {
    final usage = monitor.latest;
    final network = TaskMonitor.networkSpeed(usage.sent + usage.received);
    final (String primary, String? secondary) = switch (part) {
      .cpu => ('${usage.cpu.round()}% CPU 使用率', '${(usage.frequency * 100 / 2.8).round()}% 最大频率'),
      .services => ('${usage.serviceCpu.round()}% CPU 使用率', null),
      .memory => (
        '${(usage.diskMBps * 11).round()} 硬错误/秒',
        '${(usage.memory * 100 / TaskMonitor.usable).round()}% 已用物理内存',
      ),
      .disk => (
        '${usage.diskMBps.toStringAsFixed(2)} MB/秒 磁盘 I/O',
        '${math.max(usage.systemDisk, usage.dataDisk).round()}% 最高活动时间',
      ),
      .network => (
        '$network 网络 I/O',
        '${((usage.sent + usage.received) * 100 / TaskMonitor.linkSpeed).round()}% 网络使用率',
      ),
      _ => ('', null),
    };
    if (primary.isEmpty) return null;
    Widget value(String text, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Div(
          style: .new(
            width: 12,
            height: 12,
            bgColor: color,
            border: .all(borderColor: contrast ? ink : const Color(0xff000000), borderWidth: 2),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: .new(color: ink, fontSize: 12, maxLines: 1, textOverflow: .ellipsis),
          ),
        ),
      ],
    );
    return IgnorePointer(
      child: Wrap(
        spacing: 18,
        runSpacing: 2,
        children: [
          value(primary, const Color(0xff00e900)),
          if (secondary != null) value(secondary, const Color(0xff238cff)),
        ],
      ),
    );
  }

  List<_Trace> _series() {
    final history = monitor.history;
    List<double> values(double Function(Sample) read) => history.map(read).toList(growable: false);
    double scale(List<double> series) {
      final peak = series.reduce(math.max);
      var limit = 1.0;
      while (limit < peak) {
        limit *= 10;
      }
      return limit;
    }

    final cpu = _Trace('CPU - 总计', monitor.series(.cpu), secondary: values((s) => s.frequency / 2.8 * 100));
    final memory = _Trace('已用物理内存', values((s) => s.memory / TaskMonitor.usable * 100));
    final disk = values((s) => s.diskMBps);
    final diskScale = scale(disk);
    final io = _Trace(
      '磁盘',
      disk,
      maximum: diskScale,
      unit: ' MB/秒',
      secondary: values((s) => math.max(s.systemDisk, s.dataDisk) * diskScale / 100),
    );
    final traffic = values((s) => s.sent + s.received);
    final network = _Trace('网络', traffic, maximum: scale(traffic), unit: ' Mbps', secondary: values((s) => s.sent));
    final faults = values((s) => (s.diskMBps * 11).roundToDouble());
    return switch (page) {
      .overview => [cpu, io, network, memory],
      .cpu => [
        cpu,
        _Trace('服务 CPU 使用率', values((s) => s.serviceCpu)),
        for (var i = 0; i < TaskMonitor.cores; i++) _Trace('CPU $i', monitor.cpuSeries(i)),
      ],
      .memory => [
        memory,
        _Trace('提交费用', values((s) => (s.memory + 2.8 * 1024) * 100 / (23.8 * 1024))),
        _Trace('硬错误/秒', faults, maximum: scale(faults), unit: ''),
      ],
      .disk => [
        io,
        _Trace('磁盘 0 (C:) 活动时间', monitor.series(.systemDisk)),
        _Trace('磁盘 1 (D:) 活动时间', monitor.series(.dataDisk)),
      ],
      .network => [
        network,
        _Trace('WLAN 使用率', values((s) => (s.sent + s.received) * 100 / TaskMonitor.linkSpeed)),
        _Trace('WLAN 发送', values((s) => s.sent), unit: ' Mbps', maximum: scale(values((s) => s.sent))),
        _Trace('WLAN 接收', values((s) => s.received), unit: ' Mbps', maximum: scale(values((s) => s.received))),
      ],
    };
  }

  Widget _chart(_Trace trace) {
    final max = '${trace.maximum.round()}${trace.unit}';
    final unit = trace.unit == '%' ? '%' : '';
    final latest = '${trace.values.last.toStringAsFixed(1)}${trace.unit}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (_, box) => Row(
              children: [
                Expanded(
                  child: Text(trace.title, style: .new(maxLines: 1, textOverflow: .ellipsis)),
                ),
                const SizedBox(width: 4),
                Div(
                  style: .new(maxWidth: box.maxWidth * .55),
                  child: Text(max, style: .new(maxLines: 1, textOverflow: .ellipsis)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: _size.height,
            child: Tooltip(
              message: '${trace.title}: $latest',
              child: WinHistoryChart(
                darkGrid: true,
                phase: monitor.tick,
                samples: trace.values,
                secondary: trace.secondary,
                maximum: trace.maximum,
                semanticLabel: trace.title,
                semanticValue: latest,
              ),
            ),
          ),
          Row(
            children: [
              const Expanded(
                child: Text('60 秒', style: .new(maxLines: 1, textOverflow: .ellipsis)),
              ),
              Text('0$unit'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _graphToggle(bool narrow, bool visible) => WinCommandButton(
    key: const ValueKey('res-charts-toggle'),
    style: const .new(width: 27, height: 27),
    tooltip: visible ? '隐藏图表' : '显示图表',
    onPressed: () => _toggleCharts(narrow),
    child: Center(
      child: Div(
        style: .new(
          width: 18,
          height: 18,
          alignment: .center,
          borderRadius: const BorderRadius.all(.circular(999)),
          border: .all(borderColor: edge),
          bgColor: chrome,
        ),
        child: WinIcon(visible ? .right : .left, size: 11, color: ink),
      ),
    ),
  );

  Widget _graphsPane(bool narrow) {
    final traces = _series();
    return Div(
      style: .new(
        margin: const .directional(start: 4),
        bgColor: paper,
        options: WinComponents.nativeLines,
        border: .all(borderColor: edge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Div(
            style: .new(
              gradient: contrast
                  ? null
                  : LinearGradient(
                      angle: 180,
                      colors: [Color(dark ? 0xff525252 : 0xffffffff), Color(dark ? 0xff2d2d2d : 0xffb6b6b6)],
                    ),
              options: WinComponents.nativeLines,
              border: .only(borderBottom: .new(borderColor: edge)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _graphToggle(narrow, true),
                Flexible(
                  child: WinMenuButton(
                    key: const ValueKey('res-chart-size'),
                    chevron: true,
                    style: .new(height: math.max(27, font * 1.4 + 6)),
                    items: [
                      for (final size in _ChartSize.values)
                        MenuItem(title: size.title, selected: size == _size, onPressed: () => _setChartSize(size)),
                    ],
                    child: const Text('视图', style: .new(maxLines: 1, textOverflow: .ellipsis)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: WinScrollFrame(
              fixedTracks: const {.vertical},
              verticalStep: 36,
              child: KeyedSubtree(
                key: const ValueKey('res-graphs'),
                child: Scroll(
                  key: _charts,

                  children: [VirtualList.builder(itemCount: traces.length, itemBuilder: (_, i) => _chart(traces[i]))],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memoryBar() {
    final m = report.physical;
    final regions = [
      ('为硬件保留', m.reserved, const Color(0xffa6a6a6)),
      ('正在使用', m.used, const Color(0xff68a62c)),
      ('已修改', m.modified, const Color(0xffee9119)),
      ('备用', m.standby, const Color(0xff4998de)),
      ('空闲', m.free, const Color(0xff96d8f6)),
    ];
    return Padding(
      key: const ValueKey('res-memory-composition'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 4,
            children: [Text('正在使用 ${m.used} MB'), Text('可用 ${m.free + m.standby} MB')],
          ),
          const SizedBox(height: 6),
          Div(
            style: .new(
              options: WinComponents.nativeLines,
              height: 31,
              border: .all(borderColor: edge),
            ),
            child: Row(
              children: [
                for (final (name, mb, color) in regions)
                  if (mb > 0)
                    Expanded(
                      flex: mb,
                      child: Tooltip(
                        message: '$name: $mb MB',
                        child: Div(
                          style: .new(bgColor: color),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            runSpacing: 10,
            children: [
              for (final (name, mb, color) in regions)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Div(
                          style: .new(bgColor: color),
                          child: const SizedBox.square(dimension: 11),
                        ),
                        const SizedBox(width: 4),
                        Flexible(child: Text(name)),
                      ],
                    ),
                    Text('$mb MB'),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          Div(
            style: .new(bgColor: edge),
            child: const SizedBox(height: 1),
          ),
          const SizedBox(height: 8),
          for (final (name, mb) in [
            ('可用', m.free + m.standby),
            ('已缓存', m.standby + m.modified),
            ('总数', TaskMonitor.usable.toInt()),
            ('已安装', TaskMonitor.installed.toInt()),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(name, style: .new(textAlign: .end)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text('$mb MB')),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
