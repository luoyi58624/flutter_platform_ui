part of 'app.dart';

/// 设备栏和右侧图形读取同一份采样历史，切换设备、图形和窗口大小不重置数据。
class const _Performance({required final _TaskState owner}) extends StatefulWidget {
  @override
  State<_Performance> createState() => _PerformanceState();
}

class _PerformanceState extends State<_Performance> {
  final _list = GlobalKey<ScrollState>();
  final _body = GlobalKey<ScrollState>();
  final _focus = FocusNode(debugLabel: '性能设备列表');
  _TaskState get owner => widget.owner;
  TaskMonitor get monitor => owner.monitor;
  Resource get resource => owner.resource;
  Sample get data => monitor.latest;
  Color get ink => owner.ink;
  Color get muted => owner.muted;
  double get scale => MediaQuery.textScalerOf(context).scale(12) / 12;
  double get _itemHeight => math.max(74, scale * 53 + 19);
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _select(Resource next) {
    owner.update(() => owner.resource = next);
    _focus.requestFocus();
    _body.currentState?.jumpTo(0);
    if (_list.currentState == null) return;
    final p = _list.currentState!;
    final start = next.index * _itemHeight;
    final end = start + _itemHeight;
    if (start < p.offset || end > p.offset + p.viewportDimension) {
      p.jumpTo((start < p.offset ? start : end - p.viewportDimension).clamp(0, p.maxScrollExtent));
    }
  }

  void _summary() => owner.update(() => owner.summary = !owner.summary);

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !node.hasPrimaryFocus) return .ignored;
    final index = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowLeft => resource.index - 1,
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowRight => resource.index + 1,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => Resource.values.length - 1,
      _ => null,
    };
    if (index == null) return .ignored;
    _select(Resource.values[index.clamp(0, Resource.values.length - 1)]);
    return .handled;
  }

  static String _gb(double mb) => '${(mb / 1024).toStringAsFixed(1)} GB';
  String get _speed => '${monitor.frequency.toStringAsFixed(2)} GHz';
  int get _memory => (100 * data.memory / TaskMonitor.usable).round();
  String get _device => switch (resource) {
    .cpu => VirtualDevice.cpu,
    .memory => '16.0 GB',
    .systemDisk => 'NVMe SSD 256 GB',
    .dataDisk => 'SATA SSD 512 GB',
    .network => VirtualDevice.wifi,
    .gpu => VirtualDevice.gpu,
  };

  static String _compactSpeed(double mbps) => mbps >= 1 ? '${mbps.toStringAsFixed(1)} M' : '${(mbps * 1000).round()} K';

  List<String> _subtitles(Resource id) => switch (id) {
    .cpu => ['${data.cpu.round()}% $_speed'],
    .memory => ['${(data.memory / 1024).toStringAsFixed(1)}/${_gb(TaskMonitor.usable)} ($_memory%)'],
    .systemDisk || .dataDisk => ['SSD', '${data.read(id).round()}%'],
    .network =>
      monitor.connected
          ? [owner.session.prefs.network!, '↑ ${_compactSpeed(data.sent)}   ↓ ${_compactSpeed(data.received)}']
          : ['未连接'],
    .gpu => ['Intel(R) Iris(R) Xe', '${data.gpu.round()}%'],
  };

  double _maximum(Resource id) {
    if (id == .memory) return TaskMonitor.installed;
    if (id != .network) return 100;
    final peak = monitor.history.fold(
      0.0,
      (highest, sample) => math.max(highest, math.max(sample.sent, sample.received)),
    );
    return const [1.0, 5.0, 10.0, 20.0, 50.0, 100.0].firstWhere((n) => n >= peak, orElse: () => 100);
  }

  Widget _chart(
    Resource id, {
    bool small = false,
    List<double>? samples,
    List<double>? secondary,
    String? label,
    double? maximum,
    String? reading,
  }) {
    final values = samples ?? monitor.series(id);
    final other =
        secondary ??
        switch (id) {
          .network => [for (final sample in monitor.history) sample.sent],
          .cpu when owner.kernelTime && !small => [for (final value in values) value * .30],
          _ => null,
        };
    return WinHistoryChart(
      samples: values,
      secondary: other,
      maximum: maximum ?? _maximum(id),
      color: id.ink(owner.dark),
      phase: monitor.tick,
      semanticLabel: label ?? id.label,
      semanticValue:
          reading ??
          (id == .memory
              ? _gb(values.last)
              : id == .network
              ? TaskMonitor.networkSpeed(values.last)
              : '${values.last.round()}%'),
      showGrid: !small,
    );
  }

  Widget _text(String text, {double size = 13, Color? color, FontWeight? weight, TextAlign? align}) {
    return Text(
      text,
      style: .new(
        color: color ?? ink,
        fontSize: size,
        lineHeight: 1.25,
        fontWeight: weight,
        fontFeatureSettings: const [FontFeature.tabularFigures()],
        maxLines: 1,
        textOverflow: .ellipsis,
        textAlign: align,
      ),
    );
  }

  Widget _item(Resource id) {
    final values = _subtitles(id);
    final active = id == resource;
    return WinSelectionItem(
      key: ValueKey('device-${id.name}'),
      selected: active,
      current: active,
      onSelect: () => _select(id),
      onOpen: _summary,
      semanticLabel: '${id.label}，${values.join("，")}',
      style: Style(
        alignment: .centerLeft,
        onSelected: Style(bgColor: Color(owner.dark ? 0xff344e62 : 0xffcce8ff)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            if (owner.showGraphs) ...[
              SizedBox(width: 60, height: 40, child: _chart(id, small: true)),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _text(id.label, size: 16),
                  for (final v in values) _text(v, color: muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sidebar(double width) => SizedBox(
    width: width,
    child: WinScrollFrame(
      verticalStep: _itemHeight,
      child: Scroll(
        key: _list,
        children: [
          VirtualPadding(
            padding: const .fromLTRB(6, 9, 9, 8),
            child: VirtualList.builder(
              itemExtent: _itemHeight,
              itemCount: Resource.values.length,
              itemBuilder: (_, i) => _item(Resource.values[i]),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _picker() => WinMenuButton(
    key: const ValueKey('choose-device'),
    height: 34 * scale,
    semanticLabel: '切换设备',
    items: [
      for (final id in Resource.values)
        MenuItem(title: id.label, selected: id == resource, onPressed: () => _select(id)),
    ],
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: _text(resource.label, size: 18)),
        const SizedBox(width: 9),
        WinIcon(.down, size: 11, color: ink),
      ],
    ),
  );

  Widget _heading(bool narrow) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: narrow
            ? Div(
                style: .new(alignment: .centerLeft, width: '100%'),
                child: _picker(),
              )
            : _text(resource.label, size: 28, weight: FontWeight.w300),
      ),
      const SizedBox(width: 14),
      Expanded(
        flex: 2,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: _text(_device, size: narrow ? 12 : 15, align: TextAlign.right),
        ),
      ),
    ],
  );

  Widget _axis(String left, String right) => Row(
    children: [
      Expanded(child: _text(left, color: muted)),
      Expanded(
        child: _text(right, color: muted, align: TextAlign.right),
      ),
    ],
  );

  Widget _plot() {
    if (resource == .cpu && owner.logicalCores) {
      return Column(
        children: [
          for (int i = 0; i < 2; i++)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int j = 0; j < 4; j++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: j == 0 ? 0 : 3, top: i == 0 ? 0 : 3),
                        child: _chart(.cpu, samples: monitor.cpuSeries(4 * i + j), label: '逻辑处理器 ${4 * i + j}'),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    }
    if (resource == .gpu) {
      final history = monitor.series(.gpu);
      Widget engine(String label, double amount) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _axis(label, '${(history.last * amount).round()}%'),
            Expanded(
              child: _chart(.gpu, label: label, samples: [for (final n in history) n * amount]),
            ),
          ],
        ),
      );
      return Column(
        children: [
          Expanded(child: Row(children: [engine('3D', 1), const SizedBox(width: 12), engine('Copy', .12)])),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              children: [engine('Video Decode', .05), const SizedBox(width: 12), engine('Video Processing', .19)],
            ),
          ),
        ],
      );
    }
    return _chart(resource);
  }

  Widget _graphic() => WinSelectionItem(
    key: const ValueKey('task-plot'),
    onSelect: _focus.requestFocus,
    onOpen: _summary,
    semanticLabel: '${resource.label}，过去 60 秒，双击切换摘要视图',
    child: SizedBox.expand(child: _plot()),
  );

  Widget _memoryDetail() {
    final ratio = data.memory / TaskMonitor.installed;
    final standby = (1 - ratio) * .61;
    final shade = resource.ink(owner.dark);
    final used = Color.lerp(owner.paper, shade, .18)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _text('内存组成', color: muted),
        const SizedBox(height: 3),
        Div(
          style: .new(
            options: WinComponents.nativeLines,
            height: 36,
            border: .all(borderColor: shade),
          ),
          child: Row(
            children: [
              Expanded(
                flex: math.max(1, (1000 * ratio).round()),
                child: WinTooltip(
                  message: '使用中: ${_gb(data.memory)}',
                  child: Div(
                    style: .new(bgColor: used),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Div(
                style: .new(bgColor: shade),
                child: const SizedBox(width: 1, height: double.infinity),
              ),
              SizedBox(
                width: 10,
                child: CustomPaint(painter: _Hatch(shade), child: const SizedBox.expand()),
              ),
              Expanded(
                flex: math.max(1, (1000 * standby).round()),
                child: WinTooltip(
                  message: '备用: ${_gb(standby * TaskMonitor.installed)}',
                  child: const SizedBox.expand(),
                ),
              ),
              Div(
                style: .new(bgColor: shade),
                child: const SizedBox(width: 1, height: double.infinity),
              ),
              Expanded(
                flex: math.max(1, (1000 * (1 - ratio - standby)).round()),
                child: WinTooltip(
                  message: '可用: ${_gb(TaskMonitor.usable - data.memory)}',
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _diskDetail() {
    final values = [for (final sample in monitor.history) sample.transfer(resource)];
    final peak = values.reduce(math.max);
    final limit = const [
      1.0,
      5.0,
      10.0,
      50.0,
      100.0,
      500.0,
    ].firstWhere((n) => n >= peak, orElse: () => peak.ceilToDouble());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _axis('磁盘传输速率', '${limit.round()} MB/秒'),
        const SizedBox(height: 2),
        SizedBox(
          height: 65,
          child: _chart(
            resource,
            samples: [for (final v in values) v * Sample.readFraction],
            secondary: [for (final v in values) v * (1 - Sample.readFraction)],
            maximum: limit,
            label: '磁盘传输速率',
            reading: '${values.last.toStringAsFixed(2)} MB/秒',
          ),
        ),
      ],
    );
  }

  /// 左侧浮动大数字与右侧硬件资料分开排版，窄窗下资料移到数字下方而不缩掉单位。
  Widget _facts(double width) {
    final main = <(String, String)>[], extra = <(String, String)>[], details = <(String, String)>[];
    switch (resource) {
      case .cpu:
        main.addAll([('利用率', '${data.cpu.round()}%'), ('速度', _speed)]);
        extra.addAll([
          ('进程', '${monitor.processes.length}'),
          ('线程', '${monitor.threads}'),
          ('句柄', _Pages._number(monitor.handles)),
        ]);
        final elapsed = monitor.upTime;
        final days = elapsed.inDays;
        extra.add(('正常运行时间', '$days:${TaskMonitor.duration(elapsed - Duration(days: days)).padLeft(8, "0")}'));
        details.addAll([
          ('基准速度', '2.80 GHz'),
          ('插槽', '1'),
          ('内核', '4'),
          ('逻辑处理器', '8'),
          ('虚拟化', '已启用'),
          ('L1 缓存', '320 KB'),
          ('L2 缓存', '5.0 MB'),
          ('L3 缓存', '12.0 MB'),
        ]);
      case .memory:
        main.addAll([('使用中(已压缩)', _gb(data.memory)), ('可用', _gb(TaskMonitor.usable - data.memory))]);
        extra.addAll([
          ('已提交', '${(data.memory / 1024 + 2.8).toStringAsFixed(1)}/23.8 GB'),
          ('已缓存', _gb((TaskMonitor.usable - data.memory) * .61)),
          ('分页缓冲池', '348 MB'),
          ('非分页缓冲池', '271 MB'),
        ]);
        details.addAll([('速度', '3200 MHz'), ('已使用的插槽', '2 / 2'), ('外形规格', 'SODIMM'), ('为硬件保留的内存', '192 MB')]);
      case .systemDisk || .dataDisk:
        final system = resource == .systemDisk;
        final active = data.read(resource);
        final speed = data.transfer(resource);
        main.addAll([('活动时间', '${active.round()}%'), ('平均响应时间', '${(active * .14).toStringAsFixed(1)} 毫秒')]);
        extra.addAll([
          ('读取速度', '${(speed * Sample.readFraction).toStringAsFixed(2)} MB/秒'),
          ('写入速度', '${(speed * (1 - Sample.readFraction)).toStringAsFixed(2)} MB/秒'),
        ]);
        final entry = system ? owner.session.files.system : owner.session.files.data;
        details.addAll([
          ('容量', '${entry.driveBytes >> 30} GB'),
          ('已使用', '${(entry.driveBytes - entry.freeBytes) >> 30} GB'),
          ('系统磁盘', system ? '是' : '否'),
          ('页面文件', system ? '是' : '否'),
          ('类型', 'SSD'),
        ]);
      case .network:
        main.addAll([('发送', TaskMonitor.networkSpeed(data.sent)), ('接收', TaskMonitor.networkSpeed(data.received))]);
        final on = monitor.connected;
        details.addAll([
          ('适配器名称', 'WLAN'),
          ('SSID', on ? owner.session.prefs.network! : '未连接'),
          ('连接类型', on ? VirtualDevice.protocol : '—'),
          ('IPv4 地址', on ? VirtualDevice.ip : '—'),
          ('IPv6 地址', on ? VirtualDevice.ip6 : '—'),
        ]);
      case .gpu:
        main.addAll([('利用率', '${data.gpu.round()}%'), ('共享 GPU 内存', '0.6/7.9 GB')]);
        details.addAll([
          ('驱动程序版本', '31.0.101.4502'),
          ('DirectX 版本', '12 (FL 12.1)'),
          ('位置', 'PCI 总线 0，设备 2'),
          ('硬件保留的内存', '128 MB'),
        ]);
    }
    Widget stat((String, String) pair, double size) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text(pair.$1, color: muted),
        _text(pair.$2, size: size, weight: FontWeight.w300),
      ],
    );
    final columns = resource == .cpu ? 3 : 2;
    final stats = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 34, runSpacing: 6, children: [for (final pair in main) stat(pair, 22)]),
        for (int i = 0; i < extra.length; i += columns) ...[
          const SizedBox(height: 7),
          Wrap(spacing: 29, runSpacing: 6, children: [for (final pair in extra.skip(i).take(columns)) stat(pair, 19)]),
        ],
      ],
    );
    final hardware = Column(
      children: [
        for (final pair in details)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              children: [
                Expanded(child: _text('${pair.$1}:', color: muted)),
                Expanded(child: _text(pair.$2)),
              ],
            ),
          ),
      ],
    );
    if (width < 515 * scale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [stats, const SizedBox(height: 13), hardware],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 55, child: stats),
        const SizedBox(width: 18),
        Expanded(flex: 45, child: hardware),
      ],
    );
  }

  Widget _details(bool narrow) => LayoutBuilder(
    builder: (context, box) {
      final inset = narrow ? 12.0 : 24.0;
      // 固定边距、两条时间轴、设备资料各占一段；小窗保留图表可读高度，改为整页滚动。
      final labels = (resource == .gpu ? 53 : 69) * scale;
      final extraChart = resource == .memory
          ? 39 + 15 * scale
          : resource.drive
          ? 67 + 15 * scale
          : 0.0;
      final stats = switch (resource) {
        .cpu || .memory => 24 + 130 * scale,
        .gpu => 12 + 60 * scale,
        _ => 15 + 75 * scale,
      };
      final chartHeight = math.max(136.0, box.maxHeight - 58 - labels - stats - extraChart);
      final axis = switch (resource) {
        .cpu => ('% 利用率', '100%'),
        .memory => ('内存使用量', _gb(TaskMonitor.installed)),
        .network => ('吞吐量', TaskMonitor.networkSpeed(_maximum(resource))),
        _ => ('活动时间', '100%'),
      };
      return WinScrollFrame(
        child: KeyedSubtree(
          key: ValueKey(resource),
          child: Scroll(
            key: _body,

            children: [
              Padding(
                padding: .fromLTRB(inset, narrow ? 7 : 17, inset, 14),
                child: Column(
                  crossAxisAlignment: .stretch,
                  children: [
                    _heading(narrow),
                    const SizedBox(height: 6),
                    if (resource != .gpu) _axis(axis.$1, axis.$2),
                    const SizedBox(height: 2),
                    SizedBox(height: chartHeight, child: _graphic()),
                    const SizedBox(height: 1),
                    _axis('60 秒', '0'),
                    if (resource == .memory) _memoryDetail(),
                    if (resource.drive) _diskDetail(),
                    const SizedBox(height: 13),
                    _facts(box.maxWidth - 2 * inset),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      onKeyEvent: _keys,
      autofocus: true,
      child: WinContextMenu(
        getItems: owner._performanceMenu,
        child: LayoutBuilder(
          builder: (context, box) {
            if (owner.summary) {
              return Padding(
                padding: const EdgeInsets.all(9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _text('${resource.label}    ${_subtitles(resource).join("  ")}', size: 14)),
                        WinCommandButton(
                          width: 27,
                          height: 24,
                          onPressed: _summary,
                          tooltip: '退出摘要视图',
                          child: WinIcon(.restore, size: 12, color: ink),
                        ),
                      ],
                    ),
                    Expanded(child: _graphic()),
                  ],
                ),
              );
            }
            final narrow = box.maxWidth < 630 || box.maxWidth < 485 * scale;
            if (narrow) return _details(true);
            final left = math.min(box.maxWidth * .34, math.max(216.0, scale * 200));
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sidebar(left),
                Div(
                  style: .new(bgColor: owner.edge),
                  child: const SizedBox(width: 1, height: double.infinity),
                ),
                Expanded(child: _details(false)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Hatch extends CustomPainter {
  const _Hatch(this.ink);
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..color = ink.withValues(alpha: .68);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (double y = 0; y < size.height + size.width; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - size.width), pen);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Hatch oldDelegate) => ink != oldDelegate.ink;
}
