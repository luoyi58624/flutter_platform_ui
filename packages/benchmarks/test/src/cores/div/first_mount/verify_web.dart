import 'dart:convert';
import 'dart:js_interop';

import 'package:core_widgets/cores.dart' show RenderDiv, StyleEngin;
import 'package:core_widgets/style.dart' show Dimension, Style;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/rendering.dart';

import '../../../../../../core_widgets/test/testing.dart' show FieldMask;

@JS('mountResult')
external set _result(JSString value);

/// 用发布版 dart2js 验证位运算、真实尺寸和生产模式的内容互斥与释放。单独构建，不预热计时进程。
void main() {
  void check(bool ok, String reason) {
    if (!ok) throw StateError(reason);
  }

  void rejects(void Function() change) {
    try {
      change();
    } on StateError {
      return;
    }
    throw StateError('发布模式未阻止非法写入');
  }

  try {
    check(kReleaseMode, '需要 Web Release');
    var all = FieldMask.empty;
    for (var i = 59; i >= 0; i--) {
      all = FieldMask.setBit(all, i);
      check(FieldMask.lowestIndex(all) == i, '最低位 $i');
    }
    for (var i = 0; i < 60; i++) {
      check(FieldMask.has(all, i) && FieldMask.lowestIndex(all) == i, '跨段 $i');
      all = FieldMask.clearBit(all, i);
    }
    check(all.isEmpty, '位图未清空');

    const declaration = Style(
      width: '50%',
      height: 8,
      sm: .new(vars: {#sm: true}),
      md: .new(vars: {#md: true}),
      onDark: .new(vars: {#dark: true}),
      onHover: .new(height: 16),
      onSelected: .new(width: 'auto'),
      onDisabled: .new(vars: {#disabled: true}),
    );
    final box = RenderDiv.resolved(.initial);
    for (var flags = 0; flags < 32; flags++) {
      final narrow = flags & 1 != 0;
      final dark = flags & 2 != 0;
      final hover = flags & 4 != 0;
      final selected = flags & 8 != 0;
      final disabled = flags & 16 != 0;
      final style = StyleEngin.resolveWith(
        declaration,
        brightness: dark ? .dark : .light,
        breakpointWidth: narrow ? 640 : 641,
        hovered: hover,
        selected: selected,
        disabled: disabled,
      );
      final vars = style.vars;
      check(vars.containsKey(#sm) == narrow && vars[#md] == true, '断点 $flags');
      check(vars.containsKey(#dark) == dark && vars.containsKey(#disabled) == disabled, '状态 $flags');
      check(style.box.width == (selected ? null : const Dimension.percent(50)), '语义宽度 $flags');
      box.applyStyle(style);
      box.layout(const BoxConstraints(maxWidth: 160, maxHeight: 40));
      check(box.size == Size(selected ? 0 : 80, hover && !disabled ? 16 : 8), '实际尺寸 $flags: ${box.size}');
    }
    final child = RenderProxyBox();
    box.add(child);
    rejects(() => box.updateContent('mixed'));
    box.remove(child);
    box.updateContent('text');
    rejects(() => box.add(child));
    child.dispose();
    box.dispose();
    rejects(() => box.applyStyle(.initial));
    _result = jsonEncode({'check': 'ok', 'bits': 60, 'combinations': 32, 'guards': 3}).toJS;
  } catch (error, stack) {
    _result = jsonEncode({'error': '$error\n$stack'}).toJS;
  }
}
