import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// 把越出 Flutter 宿主的鼠标移动和抬起继续派给按下时的视图。
class SelectionMouseCapture {
  /// 在 Flutter 命中测试前记录浏览器分配的 pointerId，所有会话共用监听。
  SelectionMouseCapture() {
    if (_clients++ == 0) {
      web.window.addEventListener('pointerdown', _rememberDown, true.toJS);
      web.window.addEventListener('pointerup', _forgetDown, true.toJS);
      web.window.addEventListener('pointercancel', _forgetDown, true.toJS);
      web.window.addEventListener('blur', _forgetOnBlur);
    }
  }

  static int _clients = 0;
  static ({int id, List<web.EventTarget> path})? _down;
  static final _rememberDown = ((web.PointerEvent event) {
    if (event.isTrusted && event.pointerType == 'mouse' && event.button == 0 && event.isPrimary) {
      _down = (id: event.pointerId, path: event.composedPath().toDart);
    }
  }).toJS;
  static final _forgetDown = ((web.PointerEvent event) {
    if (_down?.id == event.pointerId) _down = null;
  }).toJS;
  static final _forgetOnBlur = ((web.Event _) {
    _down = null;
  }).toJS;

  int? _id;
  web.Element? _target;
  void Function()? _onLost;
  late final _blur = ((web.Event _) => _onLost?.call()).toJS;
  late final _lostCapture = ((web.PointerEvent event) {
    if (event.pointerId == _id && _target?.hasPointerCapture(event.pointerId) == false) _onLost?.call();
  }).toJS;

  /// 只捕获实际接受了本次选择的 Flutter 视图内的原始按下目标。
  void capture(int viewId, void Function() onLost) {
    final down = _down;
    final host = ui_web.views.getHostElement(viewId) as web.Element?;
    if (down == null || host == null || !down.path.contains(host) || web.document.pointerLockElement != null) return;
    for (final node in down.path) {
      if (!node.isA<web.Element>()) continue;
      final target = node as web.Element;
      if (!host.contains(target)) continue;
      if (!target.isConnected) return;
      target.setPointerCapture(down.id);
      _down = null;
      _target = target;
      _id = down.id;
      _onLost = onLost;
      web.window.addEventListener('lostpointercapture', _lostCapture, true.toJS);
      web.window.addEventListener('blur', _blur);
      return;
    }
  }

  /// 先撤下丢失通知，再解除浏览器捕获，避免正常抬起被当成取消。
  void release() {
    final target = _target;
    final id = _id;
    if (target == null || id == null) return;
    web.window.removeEventListener('lostpointercapture', _lostCapture, true.toJS);
    web.window.removeEventListener('blur', _blur);
    _onLost = null;
    _target = null;
    _id = null;
    if (target.hasPointerCapture(id)) target.releasePointerCapture(id);
  }

  /// 最后一个会话销毁后移除页面级监听。
  void dispose() {
    release();
    if (--_clients == 0) {
      web.window.removeEventListener('pointerdown', _rememberDown, true.toJS);
      web.window.removeEventListener('pointerup', _forgetDown, true.toJS);
      web.window.removeEventListener('pointercancel', _forgetDown, true.toJS);
      web.window.removeEventListener('blur', _forgetOnBlur);
      _down = null;
    }
  }
}
