import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 取消 ElEvent 已接管右键对应的浏览器菜单。
abstract final class WebContextMenu {
  static var _installed = false;
  static var _claimed = false;

  /// 取消与 ElEvent 已接管的右键按下对应的浏览器菜单。
  static void suppress() {
    if (!_installed) {
      _install();
      _installed = true;
    }
    _claimed = true;
  }

  static void _install() {
    final capture = true.toJS;
    final reset = ((web.Event _) => _claimed = false).toJS;
    // 浏览器可能在按下或松开时派发 contextmenu，保留认领直到收到该事件或下一次指针输入。
    web.document.addEventListener('pointerdown', reset, capture);
    web.document.addEventListener('pointercancel', reset, capture);
    web.document.addEventListener(
      'contextmenu',
      ((web.MouseEvent event) {
        if (!_claimed || event.button != 2) return;
        _claimed = false;
        event.preventDefault();
      }).toJS,
      capture,
    );
  }
}
