part of 'host.dart';

/// 一次面板展示只对应一张命令表。几何变化复用它，范围变化或面板关闭立即使它失效。
class _Commands {
  _Commands(this.host, this.toolbar)
    : opening = ++host._opening,
      revision = host._revision,
      session = host.session,
      source = host.look,
      binding = host.session.backend.bindingIdentity;

  final _SelectionHostState host;
  final SelectionSession session;
  final SelectionFeedback? source;
  final Object binding;
  final int revision, opening;
  final bool toolbar;
  bool get _bound =>
      host._allowed &&
      session == host.session &&
      host._revision == revision &&
      identical(binding, session.backend.bindingIdentity) &&
      host.look == source;
  bool get valid =>
      _bound && (toolbar ? host._toolbar == this && host._toolbarVisible : host._menu == this && host.menu != null);
  SelectionActions get actions => host.widget.actions(toolbar: toolbar);
  late final SelectionActions initial = actions;
  late final String? text = initial.selectedText?.call();

  late final items = <ContextMenuButtonType, VoidCallback?>{
    for (final type in initial.types)
      if (initial.command(type) != null) type: () => _invoke(type) else if (!toolbar) type: null,
  };

  void _invoke(ContextMenuButtonType type) {
    if (!valid) return;
    final run = actions.command(type);
    if (run == null) return;
    run();
    if (!_bound) return;
    if (!toolbar) {
      host._closeMenu();
    } else if (type == .selectAll) {
      session.showChrome();
    } else {
      session.hideToolbar();
    }
  }

  List<ElMenuItem> labels(BuildContext context, {List<_ProcessTextEntry> catalog = const [], bool enabled = true}) {
    final labels =
        Localizations.of<WidgetsLocalizations>(context, WidgetsLocalizations) ?? const DefaultWidgetsLocalizations();
    final modifier = defaultTargetPlatform == TargetPlatform.macOS ? '⌘' : 'Ctrl+';
    ElMenuItem standard(ContextMenuButtonType type) {
      final run = enabled ? items[type] : null;
      final (label, key) = switch (type) {
        .copy => (labels.copyButtonLabel, 'C'),
        .cut => (labels.cutButtonLabel, 'X'),
        .paste => (labels.pasteButtonLabel, 'V'),
        _ => (labels.selectAllButtonLabel, 'A'),
      };
      return ElMenuItem(
        title: label,
        shortcut: toolbar ? null : '$modifier$key',
        disabled: run == null,
        onPressed: run,
      );
    }

    if (!toolbar) return List.unmodifiable(items.keys.map(standard));
    final value = text;
    final link = value == null ? null : _webUri(value.trim());
    final extra = value != null && value.trim().isNotEmpty;
    ElMenuItem command(String label, VoidCallback run, [Widget? icon]) => ElMenuItem(
      title: label,
      leading: icon,
      disabled: !enabled,
      onPressed: !enabled
          ? null
          : () {
              if (!valid) return;
              session.hideToolbar();
              initial.dismiss?.call();
              run();
            },
    );
    bool first(ContextMenuButtonType type) => type == .cut || type == .copy;
    return List.unmodifiable([
      if (extra && link != null) command(link.host, () => launchUrl(link, mode: LaunchMode.externalApplication)),
      ...items.keys.where(first).map(standard),
      if (extra && (defaultTargetPlatform == TargetPlatform.android || _ios))
        command(labels.shareButtonLabel, () => SystemChannels.platform.invokeMethod<void>('Share.invoke', value)),
      ...items.keys.where((item) => !first(item)).map(standard),
      if (extra && link == null)
        for (final entry in catalog)
          command(entry.label, () async {
            final replace = initial.replace;
            try {
              final result = await _service.processTextAction(entry.id, value, replace == null);
              if (result != null && _bound && host._opening == opening && actions.replace != null) {
                replace?.call(result);
              }
            } on PlatformException {
              // 用户退出或系统处理器已卸载，保留原始文本。
            } on MissingPluginException {
              // 宿主没有可用的文本处理器。
            }
          }, entry.icon == null ? null : ElImageView.memory(entry.icon!, width: 20, height: 20)),
    ]);
  }
}

final _service = DefaultProcessTextService();
typedef _ProcessTextEntry = ({String id, String label, Uint8List? icon});

const _channel = MethodChannel('el/android_process_text_icons');
Future<Map<String, Uint8List>> queryProcessTextIcons(List<String> ids) async {
  try {
    return await _channel.invokeMapMethod<String, Uint8List>('queryIcons', ids) ?? const {};
  } on MissingPluginException {
    return const {};
  } on PlatformException {
    return const {};
  }
}

Future<List<_ProcessTextEntry>> _loadActions() async {
  try {
    final actions = await _service.queryTextActions();
    final icons = actions.isEmpty
        ? const <String, Uint8List>{}
        : await queryProcessTextIcons([for (final a in actions) a.id]);
    return [for (final a in actions) (id: a.id, label: a.label, icon: icons[a.id])];
  } on PlatformException {
    return [];
  } on MissingPluginException {
    return [];
  }
}

class const _Toolbar(final _SelectionHostState host, final _Commands? commands, final double handleHeight)
    extends StatefulWidget {
  @override
  State<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<_Toolbar> with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 195),
    reverseDuration: const Duration(milliseconds: 110),
  );
  late final _progress = CurvedAnimation(parent: _motion, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
  bool _queried = false;
  _Commands? shown;
  Timer? deadline;
  List<_ProcessTextEntry>? catalog;
  List<_ProcessTextEntry> entries = [];
  bool above = true;
  AxisDirection edge = AxisDirection.up;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Toolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.commands != widget.commands) _sync();
  }

  void _sync() {
    final request = widget.commands;
    final text = request?.text?.trim();
    if (defaultTargetPlatform == TargetPlatform.android &&
        text != null &&
        text.isNotEmpty &&
        _webUri(text) == null &&
        catalog == null) {
      // 同一个面板只查询一次。超时先展示常规命令，迟到的图标留到下次打开，避免主栏跳动。
      if (!_queried) {
        _queried = true;
        _loadActions().then((items) {
          if (!mounted) return;
          catalog = items;
          if (deadline != null) setState(_sync);
        });
      }
      deadline ??= Timer(const Duration(milliseconds: 300), () {
        catalog ??= const [];
        setState(_sync);
      });
      return;
    }
    deadline?.cancel();
    deadline = null;
    final transition = widget.host.transition;
    final animate =
        MediaQuery.maybeDisableAnimationsOf(context) != true &&
        (transition == null ? _android : transition.totalDuration > Duration.zero);
    if (request != null) {
      if (shown != request) entries = catalog ?? const [];
      shown = request;
      if (!animate) {
        _motion.value = 1;
      } else if (!_motion.isForwardOrCompleted) {
        if (transition == null) {
          _motion.forward();
        } else {
          _motion.animateTo(1, duration: transition.totalDuration, curve: transition.delayedCurve);
        }
      }
    } else if (shown != null) {
      if (!animate || _motion.isDismissed) {
        shown = null;
        _motion.value = 0;
      } else if (_motion.status != AnimationStatus.reverse) {
        final exit = transition == null
            ? _motion.reverse()
            : _motion.animateBack(0, duration: transition.totalDuration, curve: transition.delayedCurve);
        exit.then((_) {
          if (mounted && widget.commands == null) setState(() => shown = null);
        });
      }
    }
  }

  @override
  void dispose() {
    deadline?.cancel();
    _progress.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final commands = shown;
    final host = widget.host;
    final panel = host.toolbar;
    final points = host.session.endpointsListenable.value;
    if (commands == null || panel == null || points == null) return const ElView();
    final start = points.start, end = points.end;
    if (start.visible != end.visible) edge = start.visible ? AxisDirection.up : AxisDirection.down;
    final mid = (start.globalPosition.dx + end.globalPosition.dx) / 2;
    var anchor =
        points.toolbarAnchor ??
        Rect.fromPoints(
          Offset(mid, math.min(start.globalPosition.dy, end.globalPosition.dy)),
          Offset(mid, math.max(start.globalBottom.dy, end.globalBottom.dy)),
        );
    final media = MediaQuery.of(context);
    var viewport = ElPopupGeometry.viewport(media.size, media);
    if (points.dockViewport case final dock?) {
      viewport = viewport.intersect(dock);
      if (viewport.isEmpty) return const ElView();
      final side = (anchor.bottom <= viewport.top
          ? AxisDirection.up
          : anchor.top >= viewport.bottom
          ? AxisDirection.down
          : edge);
      anchor = selectionToolbarEdgeAnchor(viewport, side);
    }
    final visible = commands == widget.commands && commands.valid;
    final top = host.local(anchor.topCenter), bottom = host.local(anchor.bottomCenter);
    final box =
        Overlay.maybeOf(context, rootOverlay: true)?.context.findRenderObject() ??
        host._bodyKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize) {
      viewport = Rect.fromPoints(box.globalToLocal(viewport.topLeft), box.globalToLocal(viewport.bottomRight));
    }
    Offset? locate(Matrix4 matrix, Size size, Rect? clip) {
      final rect = Rect.fromPoints(MatrixUtils.transformPoint(matrix, top), MatrixUtils.transformPoint(matrix, bottom));
      if (clip != null && !clip.overlaps(rect.inflate(1))) return null;
      final placement = selectionToolbarPlacement(
        anchor: rect,
        viewport: viewport,
        childSize: size,
        handleHeight: widget.handleHeight,
      );
      if (placement.isAbove != above) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && shown == commands && above != placement.isAbove) setState(() => above = placement.isAbove);
        });
      }
      return placement.offset;
    }

    final Animation<double> progress = host.transition == null ? _progress : _motion;
    final animated = FadeTransition(
      opacity: host.transition == null
          ? _motion.drive(CurveTween(curve: const Interval(0, .76, curve: Curves.easeOut)))
          : _motion,
      child: SlideTransition(
        position: progress.drive(Tween(begin: Offset(0, above ? .23 : -.23), end: Offset.zero)),
        child: ScaleTransition(
          alignment: above ? Alignment.bottomCenter : Alignment.topCenter,
          scale: progress.drive(Tween(begin: .79, end: 1.0)),
          child: ElView(
            key: selectionToolbarKey,
            style: ElStyle(
              maxWidth: math.max(0, viewport.width - 12),
              maxHeight: math.max(0, viewport.height - 12),
              pointerEvents: visible ? .auto : .none,
            ),
            child: panel(
              context,
              commands.labels(context, catalog: entries, enabled: visible),
              isAbove: above,
            ),
          ),
        ),
      ),
    );
    return _Position(
      host._link,
      locate,
      child: ExcludeFocus(
        child: ExcludeSemantics(excluding: !visible, child: animated),
      ),
    );
  }
}

const selectionToolbarGap = 6.0;
Uri? _webUri(String text) {
  if (RegExp(r'\s').hasMatch(text)) return null;
  final uri = Uri.tryParse(text.toLowerCase().startsWith('www.') ? 'https://$text' : text);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

/// 选区两端均不可见时，将锚点放到仍可见的正文视口边缘。
Rect selectionToolbarEdgeAnchor(Rect viewport, AxisDirection edge) =>
    Rect.fromCenter(center: edge == AxisDirection.up ? viewport.topCenter : viewport.bottomCenter, width: 0, height: 0);

/// 按同一坐标系计算位置；viewport 已排除安全区和键盘，本函数再保留统一边距。
({Offset offset, bool isAbove}) selectionToolbarPlacement({
  required Rect anchor,
  required Rect viewport,
  required Size childSize,
  required double handleHeight,
}) {
  final left = viewport.left + selectionToolbarGap;
  final right = math.max(left, viewport.right - selectionToolbarGap - childSize.width);
  final top = viewport.top + selectionToolbarGap;
  final bottom = math.max(top, viewport.bottom - selectionToolbarGap - childSize.height);
  final above = anchor.top - selectionToolbarGap - childSize.height;
  final isAbove = above >= top;
  return (
    offset: Offset(
      (anchor.center.dx - childSize.width / 2).clamp(left, right),
      (isAbove ? above : anchor.bottom + handleHeight + selectionToolbarGap).clamp(top, bottom),
    ),
    isAbove: isAbove,
  );
}
