import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderMetaData;
import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/session.dart';
import 'store.dart';
import 'transfer_dialog.dart';

/// 通过实际绘制树寻找放置目标，不保存跨窗口坐标和已滚出视口的行。
/// [item] 是指针下的具体项目，空白处和非文件夹项目退回到 [directory]。
class const FileSite({
  super.key,
  required final Widget child,
  final Entry? item,
  final Entry? directory,
  final bool desktop = false,
  final ValueChanged<List<Entry>>? onReceived,
}) extends StatelessWidget {
  Entry? get destination => item?.folder == true ? item : directory;

  static FileSite? at(PointerEvent event) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    for (final hit in result.path) {
      final target = hit.target;
      if (target is RenderMetaData && target.metaData is WinScrollFrame) return null;
      if (target is RenderMetaData && target.metaData is FileSite) return target.metaData as FileSite;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => MetaData(metaData: this, behavior: HitTestBehavior.translucent, child: child);
}

/// 一次跨窗口拖动。拖动中只移动无命中反馈；松手时重新命中，统一交给磁盘做原子校验。
/// 不向宿主操作系统发起文件拖放。跨盘默认复制，同盘默认移动，Ctrl/Shift 可覆盖。
class FileDrag {
  FileDrag(this.session, this.items);

  final DesktopSession session;
  final List<Entry> items;
  OverlayEntry? _overlay;
  Offset _point = Offset.zero;
  Entry? _target;
  bool _copy = false;

  static Entry? _drive(Entry item) =>
      item.kind == .drive ? item : item.ancestors.where((p) => p.kind == .drive).firstOrNull;

  bool _resolve(FileSite? site) {
    _target = null;
    final folder = site?.destination;
    final files = session.files;
    if (folder == null || !files.available(folder) || items.isEmpty) return false;
    if (items.any((e) => !files.available(e) || e.kind == .drive || e.kind == .location)) return false;
    final recycle = folder == files.recycle;
    if (!recycle && !folder.writable) return false;
    if (items.any((e) => e == folder || folder.ancestors.contains(e))) return false;
    final keys = HardwareKeyboard.instance;
    _copy =
        !recycle && (keys.isControlPressed || !keys.isShiftPressed && items.any((e) => _drive(e) != _drive(folder)));
    if (!_copy && items.any((e) => e.protected || e.readOnly)) return false;
    _target = folder;
    return true;
  }

  void update(BuildContext context, PointerEvent event, {FileSite? site}) {
    final overlay = Overlay.of(context);
    _point = (overlay.context.findRenderObject()! as RenderBox).globalToLocal(event.position);
    _resolve(site ?? FileSite.at(event));
    if (_overlay == null) {
      _overlay = OverlayEntry(builder: _feedback);
      overlay.insert(_overlay!);
    } else {
      _overlay!.markNeedsBuild();
    }
  }

  Widget _feedback(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final target = _target;
    final remove = target == session.files.recycle;
    final action = target == null ? '无法放置在此位置' : '${_copy ? "复制" : "移动"}到 ${target.name}';
    return Stack(
      children: [
        Positioned(
          left: (_point.dx + 13).clamp(0, math.max(0.0, size.width - 232)),
          top: (_point.dy + 16).clamp(0, math.max(0.0, size.height - 66)),
          child: Div(
            style: .new(pointerEvents: .none),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Div(style: .new(opacity: .75), child: ShellIcon.entry(items.first, size: 34)),
                Div(
                  style: .new(
                    maxWidth: 230,
                    padding: const .symmetric(horizontal: 6, vertical: 3),
                    bgColor: const .new(0xfff9f9f9),
                    border: .all(borderColor: const .new(0xff959595)),
                    boxShadow: const [BoxShadow(color: Color(0x2c000000), blurRadius: 5, offset: Offset(1, 2))],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      WinIcon(
                        target == null
                            ? .close
                            : remove
                            ? .delete
                            : _copy
                            ? .add
                            : .forward,
                        color: Color(target == null ? 0xffbb2020 : 0xff0069b9),
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          items.length > 1 ? '$action  (${items.length})' : action,
                          style: .new(
                            fontSize: 12,
                            lineHeight: 1.4,
                            color: const .new(0xff151515),
                            maxLines: 1,
                            textOverflow: .ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> release(BuildContext context, PointerEvent event) async {
    cancel();
    final site = FileSite.at(event);
    if (!_resolve(site)) return;
    final folder = _target!;
    if (folder == session.files.recycle) {
      session.attempt(() => session.files.recycleItems(items));
      return;
    }
    final result = await FileDelivery.run(
      context,
      session,
      () => session.files.planTransfer(items, folder, move: !_copy),
    );
    if (result != null && result.isNotEmpty && folder == site!.directory) site.onReceived?.call(result);
  }

  void cancel() {
    _overlay?.remove();
    _overlay?.dispose();
    _overlay = null;
  }
}
