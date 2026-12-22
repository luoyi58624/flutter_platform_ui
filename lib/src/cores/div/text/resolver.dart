part of 'engine.dart';

/// 为 ElView 的普通字符串和非交互叶子 TextSpan 提供可更新的显示文本。
///
/// 在 WidgetsFlutterBinding 初始化后安装。策略属于整个 isolate，而不是某个页面：
/// 即使节点不可见，已挂载的文字也可能传入插件。远程服务应由应用明确授权并限定来源。
abstract interface class ElTextResolver {
  /// 当前策略。换语言或过滤规则时换实例，赋 null 还原原文；现有节点在帧前统一刷新。
  static ElTextResolver? get instance => _TextResolution.current;

  static set instance(ElTextResolver? value) => _TextResolution.replace(value);

  /// 同步查找原文的显示值；null 表示跳过。异步结果可先返回原文，再发布译文。
  ///
  /// 不在这里阻塞、修改全局策略或同步通知其他节点。结果可共享，空串也是有效显示值。
  /// 调用方只增删监听；插件需等到最后一个监听移除后再回收结果，主动隔离过期请求。
  ValueListenable<String>? resolve(String source);
}

/// 全局策略只在更换时扫描标准渲染根。常规回包仅保存本帧真正通知过的绑定。
abstract final class _TextResolution {
  static ElTextResolver? current;
  static int generation = 0;
  static bool _rescan = false;
  static bool _scheduled = false;
  static final _pending = <_TextBinding>{};

  static String? sourceOf(Object? value) {
    if (value is String) return value.isEmpty ? null : value;
    if (value is! TextSpan ||
        value.runtimeType != TextSpan ||
        value.children != null ||
        value.recognizer != null ||
        value.onEnter != null ||
        value.onExit != null ||
        value.semanticsLabel != null ||
        value.spellOut == true) {
      return null;
    }
    final text = value.text;
    return text == null || text.isEmpty ? null : text;
  }

  /// 仅对已通过 sourceOf 筛选的无子项、无交互、无独立读法的叶子换字。
  static TextSpan withText(TextSpan span, String text) => TextSpan(
    text: text,
    style: span.style,
    locale: span.locale,
    mouseCursor: span.mouseCursor,
    spellOut: span.spellOut,
    semanticsIdentifier: span.semanticsIdentifier,
  );

  static void replace(ElTextResolver? value) {
    if (identical(current, value)) return;
    current = value;
    generation++;
    if (RendererBinding.instance.renderViews.isEmpty) return;
    _rescan = true;
    _schedule();
  }

  static void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback(_flush);
  }

  static void _flush(Duration _) {
    _scheduled = false;
    final updates = _pending.toList(growable: false);
    _pending.clear();
    if (_rescan) {
      _rescan = false;
      final targets = <TextEngine>[];
      final documents = <RenderObject>[];
      void visit(RenderObject node) {
        if (node case ElRenderView(content: final TextEngine engine)) targets.add(engine);
        if (node is SelectionParticipantRegistrar) documents.add(node);
        node.visitChildren(visit);
      }

      for (final view in RendererBinding.instance.renderViews) {
        visit(view);
      }
      // 遍历期间不能触发渲染树变更。只在遍历结束后通知仍然有效的文档和引擎。
      for (final node in documents) {
        if (node.attached) (node as SelectionParticipantRegistrar).restoreSelectionTextSnapshots();
      }
      for (final engine in targets) {
        if (engine._isMounted) engine._refreshResolution();
      }
    }
    for (final binding in updates) {
      if (binding.active && binding.engine._isMounted) {
        binding.engine._updateDisplay(binding.read());
      }
    }
  }

  static void reportError() {
    // 第三方异常及其调用栈可能含有原文或凭据，不将它们交给全局日志。
    FlutterError.reportError(
      FlutterErrorDetails(library: 'ElTextResolver', exception: FlutterError('文本解析器调用失败，已忽略该结果。')),
    );
  }
}

/// 绑定自身即订阅身份。即使节点经历 A → B → A，旧任务也不能提交。
final class _TextBinding {
  _TextBinding(this.engine, this.result) : generation = _TextResolution.generation;

  final TextEngine engine;
  final ValueListenable<String> result;
  final int generation;
  // 同一个函数对象用于增删监听，兼容按 identical 存储回调的结果源。
  late final VoidCallback listener = enqueue;

  bool get active => identical(engine._binding, this) && generation == _TextResolution.generation;

  void enqueue() {
    if (active && _TextResolution._pending.add(this)) _TextResolution._schedule();
  }

  String? read() {
    try {
      return result.value;
    } catch (_) {
      engine._unbindText();
      _TextResolution.reportError();
      return null;
    }
  }
}

extension _ResolveDisplay on TextEngine {
  bool get _isMounted => (_host?.attached ?? false) && identical(_host!.content, this);

  void _unbindText() {
    final binding = _binding;
    if (binding == null) return;
    _binding = null;
    _TextResolution._pending.remove(binding);
    try {
      binding.result.removeListener(binding.listener);
    } catch (_) {
      _TextResolution.reportError();
    }
  }

  /// 首次 create 可能发生在已挂载空宿主上，此时 host.content 还没有赋值。
  String? _resolveText({Object? previous}) {
    final resolver = _TextResolution.current;
    final source = _TextResolution.sourceOf(rawChild);
    if (resolver == null || source == null || !_host!.attached) {
      _unbindText();
      return null;
    }
    if (previous != null && source == _TextResolution.sourceOf(previous)) {
      // 只换样式：复用已经提交的显示值，既不重查过滤结果，也不提前消费队列。
      if (_binding == null) return null;
      if (_binding!.active) return _plain;
    }
    _unbindText();
    try {
      final result = resolver.resolve(source);
      if (result == null) return null;
      final binding = _binding = _TextBinding(this, result);
      result.addListener(binding.listener);
      return binding.read();
    } catch (_) {
      _unbindText();
      _TextResolution.reportError();
      return null;
    }
  }

  void _refreshResolution() {
    // 从未启用时，连叶子资格也无需检查。关闭后重挂仍需还原离树前的显示值。
    if (_TextResolution.generation == 0 || (_binding?.active ?? false)) return;
    _updateDisplay(_resolveText());
  }

  void _updateDisplay(String? value) {
    final display = value ?? _TextResolution.sourceOf(rawChild);
    if (display == null || display == _plain) return;
    _commitDisplay(rawChild, display, translated: true);
  }
}
