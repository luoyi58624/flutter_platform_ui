// Windows AOT 实测入口，和画廊一样只使用两个包的公开接口。运行方式见 README。
import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' hide Icon, Table, TableCell, TableRow;
import 'package:android_ui/android_ui.dart';

void main() {
  final output = Platform.environment['UI_OUT'];
  final kind = Platform.environment['UI_KIND'];
  if (output == null || kind == null || (kind != 'tree' && kind != 'table' && kind != 'folders' && kind != 'paths')) {
    throw ArgumentError('请设 UI_KIND=tree、folders、paths 或 table 及 UI_OUT=不存在的 csv 文件路径');
  }
  final csv = File(output)..createSync(exclusive: true);
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    stderr.writeln(details);
    exit(1);
  };
  _Run(kind, csv).start();
}

/// 每个进程只挂载一个控件，防止上个场景的缓存、动画和内存混入。
class _Run {
  _Run(this.kind, this.csv);

  final String kind;
  bool get isTree => kind != 'table';

  // 同进程反复访问同一批目录，区分首次测宽、热缓存和反复改变可见行投影。
  late final phases = switch (kind) {
    'folders' => const ['jump1', 'jump2', 'jump3', 'jump4', 'toggle'],
    'paths' => const ['first', 'second', 'third', 'reverse', 'tail'],
    _ => const ['scroll', 'select', 'jump'],
  };
  final phaseRss = <String, int>{};
  final File csv;
  final boundary = GlobalKey();
  final scheduler = SchedulerBinding.instance;
  final samples = <int, ({String phase, int command})>{};
  final framework = <int, int>{};
  final timings = <int, ui.FrameTiming>{};
  late final int initialRss;
  late final int warmRss;
  static const _warmup = 18;
  int step = -_warmup;
  int revealed = 0;
  static const _count = 10000;
  static const _frames = 60;

  /// 200 条不同深度的目录链，每条含文件共 50 行，深层前缀偶尔超出 900 宽的窗口。
  TreeController _paths() {
    TreeItem branch(int base) {
      final depth = 4 + base ~/ 50 * 17 % 43;
      var nodes = [for (var i = depth; i < 50; i++) _file(base + i)];
      for (var i = depth - 1; i >= 0; i--) {
        nodes = [TreeItem(value: base + i, label: '目录 ${base + i}', leading: Icons.folder, children: nodes)];
      }
      return nodes.single;
    }

    return TreeController(items: [for (var i = 0; i < _count; i += 50) branch(i)])..expandAll();
  }

  late final tree = kind == 'paths'
      ? _paths()
      : TreeController(
          items: kind == 'folders'
              ? [
                  for (var i = 0; i < _count; i += 100)
                    TreeItem(
                      value: i,
                      label: '目录 ${i ~/ 100}',
                      leading: Icons.folder,
                      children: [for (var j = 1; j < 100; j++) _file(i + j)],
                    ),
                ]
              : [for (var i = 0; i < _count; i++) _file(i)],
          expandedKeys: kind == 'folders' ? [for (var i = 0; i < _count; i += 100) i] : const [],
        );

  TreeItem _file(int i) => TreeItem(value: i, label: '项目文件 $i.dart', leading: Icons.code);

  late final table = TableController(
    rowKey: 'id',
    columns: const [
      TableColumn(type: .checkbox),
      TableColumn(prop: 'id', title: '编号'),
      TableColumn(prop: 'name', title: '成员', minWidth: 120),
      TableColumn(prop: 'role', title: '项目角色', minWidth: 120),
      TableColumn(prop: 'pending', title: '待办', align: .end),
    ],
    data: [
      for (var i = 0; i < _count; i++) {'id': i, 'name': '成员 $i', 'role': '客户端开发', 'pending': i % 12},
    ],
  );

  Timer? flush;

  void start() {
    initialRss = ProcessInfo.currentRss;
    scheduler.addTimingsCallback(_record);
    Timer(const Duration(seconds: 8), () {
      stderr.writeln('缺帧或超时：step=$step，收集 ${timings.length}/${samples.length}');
      exit(2);
    });
    Components.instance = const AndroidComponents();
    runApp(
      App(
        child: WidgetsApp(
          color: const Color(0xff5933c5),
          localizationsDelegates: AndroidComponents.localizationsDelegates,
          builder: (context, _) => Center(
            child: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: const Color(0xffffffff),
                child: SizedBox(
                  width: 900,
                  height: 600,
                  child: isTree
                      ? SizedBox(height: 600, child: Tree(controller: tree))
                      : SizedBox(height: 600, child: Table(controller: table)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    scheduler.addPostFrameCallback((_) => scheduler.scheduleFrameCallback(_advance));
  }

  /// 在引擎帧开始执行命令，按真实构建区间关联批量到达的引擎统计，不用延时猜测采样窗口。
  void _advance(Duration _) {
    if (step == 0) warmRss = ProcessInfo.currentRss;
    final phase = step < 0 ? 'scroll' : phases[step ~/ _frames];
    final key = switch (phase) {
      'scroll' => step.abs() + 1,
      'select' => _frames + step % 8,
      'jump' => (step * 797) % (_count - 20),
      // 73 与 200 互质，前三组互不重叠；第四组原路返回，第五组在首尾之间来回。
      'first' || 'second' || 'third' => (step * 73 % 200) * 50 + 30,
      'reverse' => ((4 * _frames - 1 - step) * 73 % 200) * 50 + 30,
      'tail' => step.isOdd ? _count - 1 : 0,
      _ => (step % _frames * 797) % (_count - 120),
    };
    final number = Timeline.now;
    final clock = Stopwatch()..start();
    if (phase == 'toggle') {
      tree.toggleExpansion(0);
    } else if (phase == 'select') {
      if (isTree) {
        tree.selectedKey = key;
      } else {
        table.selectedRowKeys = [key];
      }
    } else if (isTree) {
      final scroll = tree.scrollState!;
      final offset = key == _count - 1 ? scroll.maxScrollExtent : key * 48.0;
      scroll.jumpTo(offset);
      if (scroll.offset == offset) revealed++;
    } else {
      unawaited(
        table.scrollTo(key).then((ok) {
          if (ok) revealed++;
        }),
      );
    }
    if (step >= 0) {
      samples[number] = (phase: phase, command: clock.elapsedMicroseconds);
      final last = (step + 1) % _frames == 0;
      scheduler.addPostFrameCallback((_) {
        framework[number] = clock.elapsedMicroseconds;
        if (last) phaseRss[phase] = ProcessInfo.currentRss;
      });
    }
    if (++step < _frames * phases.length) {
      scheduler.scheduleFrameCallback(_advance);
    } else {
      // Release 按批上报，尾帧需要后续帧触发刷新。刷新帧不计入样本。
      flush = Timer.periodic(const Duration(milliseconds: 150), (_) => scheduler.scheduleFrame());
    }
  }

  void _record(List<ui.FrameTiming> batch) {
    for (final timing in batch) {
      final start = timing.timestampInMicroseconds(ui.FramePhase.buildStart);
      final end = timing.timestampInMicroseconds(ui.FramePhase.buildFinish);
      for (final stamp in samples.keys) {
        if (stamp >= start && stamp <= end) timings[stamp] = timing;
      }
    }
    if (samples.length != _frames * phases.length ||
        batch.isEmpty ||
        batch.last.timestampInMicroseconds(ui.FramePhase.buildStart) <= samples.keys.last) {
      return;
    }
    flush?.cancel();
    scheduler.removeTimingsCallback(_record);
    if (isTree && tree.visibleNodes.length != _count) throw StateError('目录未还原');
    final nonScrolling = kind == 'paths' ? 0 : 1;
    if (revealed != _warmup + (phases.length - nonScrolling) * _frames) throw StateError('定位只成功 $revealed 次');
    final out = StringBuffer(
      'phase,frame,command_start_us,command_us,framework_us,build_us,raster_us,initial_rss,warm_rss,end_rss,peak_rss,phase_rss\n',
    );
    final rss = ProcessInfo.currentRss;
    final peak = ProcessInfo.maxRss;
    for (final entry in samples.entries) {
      final t = timings[entry.key];
      if (t == null) stderr.writeln('引擎未返回帧 ${entry.key} 的统计，保留空字段');
      out.writeln(
        '${entry.value.phase},${t?.frameNumber ?? ''},${entry.key},${entry.value.command},${framework[entry.key]!},'
        '${t?.buildDuration.inMicroseconds ?? ''},'
        '${t?.rasterDuration.inMicroseconds ?? ''},$initialRss,$warmRss,$rss,$peak,${phaseRss[entry.value.phase]!}',
      );
    }
    csv.writeAsStringSync(out.toString());
    unawaited(_capture());
  }

  /// 在计时结束后才读回末帧，供核对确实绘制了目标行。
  Future<void> _capture() async {
    final box = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage();
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    File('${csv.path}.png')
      ..createSync(exclusive: true)
      ..writeAsBytesSync(png.buffer.asUint8List());
    exit(timings.length == samples.length ? 0 : 3);
  }
}
