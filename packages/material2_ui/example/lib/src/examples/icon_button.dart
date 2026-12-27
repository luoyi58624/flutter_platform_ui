import 'dart:async';

import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 两本相册各自维护收藏与分享状态。仅模拟上传，不请求照片、存储或网络权限。
class IconButtonExample extends StatelessWidget {
  const IconButtonExample({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 864),
      child: const MyCard(
        title: '旅行相册 · 本地演示',
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            _Album('海岸漫步', Icons.beach_access_outlined, 12),
            M2Divider(size: 24),
            _Album('山间露营', Icons.landscape_outlined, 26, saved: true, uploaded: true),
          ],
        ),
      ),
    ),
  );
}

enum _Sync { local, sending, private, shared }

class _Album extends StatefulWidget {
  const _Album(this.name, this.icon, this.count, {this.saved = false, this.uploaded = false});

  final String name;
  final IconData icon;
  final int count;
  final bool saved;
  final bool uploaded;

  @override
  State<_Album> createState() => _AlbumState();
}

class _AlbumState extends State<_Album> {
  late bool _saved = widget.saved;
  late _Sync _sync = widget.uploaded ? .private : .local;
  Timer? _upload;

  void _toggleBackup() {
    if (_sync == .sending) return;
    if (_sync != .local) {
      // 移除副本同时关闭分享，保留本机相册与收藏。
      setState(() => _sync = .local);
      return;
    }
    setState(() => _sync = .sending);
    _upload = Timer(const Duration(milliseconds: 1600), () => setState(() => _sync = .private));
  }

  @override
  void dispose() {
    _upload?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    final online = _sync == .private || _sync == .shared;
    final shared = _sync == .shared;
    final status = switch (_sync) {
      .local => '仅在本机',
      .sending => '正在上传',
      .private => '上传完成',
      .shared => '正在分享',
    };
    return Wrap(
      alignment: .spaceBetween,
      crossAxisAlignment: .center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Row(
          mainAxisSize: .min,
          spacing: 12,
          children: [
            Icon(widget.icon, size: 36, color: theme.primary),
            Flexible(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                spacing: 2,
                children: [
                  Text(widget.name, style: const TextStyle(fontSize: 16, fontWeight: .w600)),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      '${widget.count} 张 · $status',
                      // RTL 下镜像操作顺序，但保留中文数量与单位的读序。
                      textDirection: .ltr,
                      style: TextStyle(color: theme.currentColor.withValues(alpha: .72)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: .min,
          children: [
            M2IconButton(
              icon: _saved ? Icons.star : Icons.star_border,
              type: .warning,
              semanticLabel: widget.name,
              tooltip: _saved ? '取消收藏' : '收藏',
              onTap: (_) => setState(() => _saved = !_saved),
            ),
            M2IconButton(
              icon: online ? Icons.cloud_off_outlined : Icons.cloud_upload_outlined,
              type: online ? null : .primary,
              semanticLabel: widget.name,
              tooltip: online
                  ? '移除云端副本'
                  : _sync == .sending
                  ? '正在上传'
                  : '上传相册',
              loading: _sync == .sending,
              onTap: (_) => _toggleBackup(),
            ),
            M2IconButton(
              icon: shared ? Icons.link_off : Icons.share,
              type: shared ? .primary : null,
              semanticLabel: widget.name,
              tooltip: !online
                  ? '上传后可分享'
                  : shared
                  ? '停止分享'
                  : '开启分享',
              disabled: !online,
              onTap: (_) => setState(() => _sync = shared ? .private : .shared),
            ),
          ],
        ),
      ],
    );
  }
}
