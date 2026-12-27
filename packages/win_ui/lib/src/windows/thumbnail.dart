part of 'window.dart';

/// 标题、图标与窗口缩略图组成的切换目标。用户可以点击整块切换，也可单独关闭窗口。
///
/// 默认激活原窗口并遵守其关闭拦截。外层切换器需要收起浮层时可用 [onPressed]、[onClose]
/// 接管相应操作。选中状态不更换缩略图的元素，连续键盘导航不会反复采样。
class const WinWindowPreview({
  super.key,
  required final WinWindow window,
  final bool selected = false,
  final bool showClose = true,
  final VoidCallback? onPressed,
  final VoidCallback? onClose,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  Widget _heading(double height, Color ink, {required bool icon, required bool close}) => SizedBox(
    height: height,
    child: Padding(
      padding: EdgeInsetsDirectional.only(start: 9, end: close ? 38 : 8),
      child: Row(
        children: [
          if (icon && window.icon != null) ...[
            SizedBox.square(dimension: 16, child: window.icon),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              window.title,
              maxLines: 1,
              overflow: .ellipsis,
              style: TextStyle(fontSize: 12, color: ink),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _close(double height, Color ink) => PositionedDirectional(
    end: 0,
    top: 0,
    child: WinCommandButton(
      width: 34,
      height: height,
      tooltip: '关闭窗口',
      onPressed: onClose ?? window.close,
      style: core.Style(
        color: ink,
        onHover: const core.Style(bgColor: Color(0xffe81123), color: Color(0xffffffff)),
        onTap: const core.Style(bgColor: Color(0xffb50d1c), color: Color(0xffffffff)),
      ),
      child: Builder(builder: (context) => WinIcon(.close, size: 13, color: Div.of(context).textStyle.color)),
    ),
  );

  Widget _card(BuildContext context, BoxConstraints box) {
    final ink = DefaultTextStyle.of(context).style.color ?? ControlSkin.of(context).ink;
    final width = box.constrainWidth(box.hasBoundedWidth ? box.maxWidth : 228);
    final height = box.constrainHeight(box.hasBoundedHeight ? box.maxHeight : 162);
    final header = math.min(34.0, height);
    final close = showClose && width >= 82 && header >= 22;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(border: selected ? Border.all(color: ink.withValues(alpha: .92), width: 2) : null),
      child: Stack(
        children: [
          Semantics(
            selected: selected,
            child: WinCommandButton(
              width: width,
              height: height,
              semanticLabel: '切换到 ${window.title}',
              focusNode: focusNode,
              onPressed: onPressed ?? window.activate,
              style: core.Style(
                bgColor: ink.withValues(alpha: selected ? .12 : .025),
                onHover: core.Style(bgColor: ink.withValues(alpha: .17)),
                onTap: core.Style(bgColor: ink.withValues(alpha: .24)),
              ),
              child: SizedBox.expand(
                child: Column(
                  children: [
                    _heading(header, ink, icon: width > 108, close: close),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(7, 0, 7, 8),
                        child: SizedBox.expand(child: WinWindowThumbnail(window: window)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (close) _close(header, ink),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: window.manager,
    builder: (context, _) => window.closed ? const SizedBox.shrink() : LayoutBuilder(builder: _card),
  );
}

/// 任务视图或任务栏的窗口缩略图。按需采样最后一次绘制的窗口，不重新挂载应用内容。
///
/// 在弹出预览时创建，退出时移除。未绘制过的窗口显示图标，不强制唤醒最小化的窗口。
class const WinWindowThumbnail({super.key, required final WinWindow window}) extends StatefulWidget {
  @override
  State<WinWindowThumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<WinWindowThumbnail> {
  ui.Image? _image;
  _PreviewBox? _waiting;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(WinWindowThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.window != widget.window) {
      _waiting?._firstFrame?.remove(_capture);
      _waiting = null;
      _image?.dispose();
      _image = null;
      _schedule();
    }
  }

  void _schedule() {
    final window = widget.window;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && window == widget.window) _capture();
    });
  }

  void _capture() {
    _waiting = null;
    if (!mounted || widget.window.closed || _image != null) return;
    final box = widget.window._previewKey.currentContext?.findRenderObject();
    if (box is! _PreviewBox) return;
    final image = box.capture(512);
    if (image != null) {
      setState(() => _image = image);
    } else if (box._paintedSize == null) {
      // 首帧前就最小化的窗口还没有图层。等待首次真正绘制，不唤醒它，也不逐帧轮询。
      _waiting = box;
      (box._firstFrame ??= {}).add(_capture);
    }
  }

  @override
  void dispose() {
    _waiting?._firstFrame?.remove(_capture);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: _image == null
        ? Center(child: SizedBox.square(dimension: 36, child: widget.window.icon))
        : RawImage(image: _image, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
  );
}

class _PreviewBoundary extends SingleChildRenderObjectWidget {
  const _PreviewBoundary({super.key, required super.child});

  @override
  _PreviewBox createRenderObject(BuildContext context) => _PreviewBox();
}

/// 记录绘制而非布局尺寸。最小化后即使工作区缩放，也只读取已有图层的有效区域。
class _PreviewBox extends RenderRepaintBoundary {
  Size? _paintedSize;
  Set<VoidCallback>? _firstFrame;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    _paintedSize = size;
    if (_firstFrame case final listeners? when listeners.isNotEmpty) {
      _firstFrame = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final capture in listeners) {
          capture();
        }
      });
    }
  }

  ui.Image? capture(double maxDimension) {
    final painted = _paintedSize;
    final surface = layer;
    if (painted == null || painted.isEmpty || surface is! OffsetLayer || !attached) return null;
    final ratio = math.min(1.0, maxDimension / painted.longestSide);
    return surface.toImageSync(Offset.zero & painted, pixelRatio: ratio);
  }
}
