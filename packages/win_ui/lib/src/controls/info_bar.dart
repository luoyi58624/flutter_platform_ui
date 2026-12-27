import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'command.dart';
import 'skin.dart';
import 'symbol.dart';

/// 信息条的语义。高对比度下仍用形状与读屏标签区别四种状态。
enum WinSeverity {
  info('信息', WinSymbol.info),
  success('成功', WinSymbol.success),
  warning('警告', WinSymbol.warning),
  error('错误', WinSymbol.error);

  const WinSeverity(this.label, this.symbol);
  final String label;
  final WinSymbol symbol;

  (Color, Color) _colors(ControlSkin skin) {
    if (skin.contrast) return (skin.paper, skin.ink);
    return switch (this) {
      info => (Color(skin.dark ? 0xff333333 : 0xfff2f2f2), skin.link),
      success => (Color(skin.dark ? 0xff223b25 : 0xffdff6dd), Color(skin.dark ? 0xff6ccb5f : 0xff0f7b0f)),
      warning => (Color(skin.dark ? 0xff433519 : 0xfffff4ce), Color(skin.dark ? 0xfffce100 : 0xff935700)),
      error => (Color(skin.dark ? 0xff442726 : 0xffffe7e9), Color(skin.dark ? 0xffff99a4 : 0xffc42b1c)),
    };
  }
}

/// 不抢走焦点的页内消息。父组件控制可见性，未提供 [onClose] 时不显示关闭命令。
/// [action] 在宽屏与正文并列，窄屏或放大字体时移到正文下面。
class const WinInfoBar(
  final String message, {
  super.key,
  final String? title,
  final WinSeverity severity = WinSeverity.info,
  final Widget? action,
  final VoidCallback? onClose,
  final String closeLabel = '关闭消息',
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final (fill, mark) = severity._colors(skin);
    final size = skin.fluent ? 14.0 : 13.0;
    final scale = MediaQuery.textScalerOf(context).scale(size) / size;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      liveRegion: true,
      label: severity.label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: skin.contrast ? skin.ink : skin.ink.withValues(alpha: .085)),
          borderRadius: BorderRadius.circular(skin.aero ? 3 : 0),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.hasBoundedWidth ? box.maxWidth : 450.0;
            final stacked = width < 470 * math.max(1, scale);
            final tiny = width < 195;
            final inset = width < 260 ? 8.0 : 14.0;
            final kind = WinIcon(severity.symbol, size: 18, color: mark);
            final label = Text.rich(
              TextSpan(
                children: [
                  if (title != null && title!.isNotEmpty)
                    TextSpan(
                      text:
                          '$title${message.isEmpty
                              ? ''
                              : stacked
                              ? '\n'
                              : '  '}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  TextSpan(text: message),
                ],
              ),
              style: TextStyle(fontSize: size, color: skin.ink, height: 1.41),
            );
            final close = onClose == null
                ? null
                : WinCommandButton(
                    semanticLabel: closeLabel,
                    tooltip: closeLabel,
                    width: 32,
                    height: 32,
                    onPressed: onClose,
                    child: const WinIcon(.close, size: 12),
                  );
            final body = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                label,
                if (action != null && stacked) ...[const SizedBox(height: 8), action!],
              ],
            );
            return SizedBox(
              width: width,
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(inset, 7, close == null ? inset : 5, 7),
                child: tiny
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [if (width >= 72) kind, const Spacer(), ?close]),
                          const SizedBox(height: 4),
                          body,
                        ],
                      )
                    : Row(
                        crossAxisAlignment: stacked ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(top: stacked ? 6 : 0),
                            child: kind,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: body),
                          ),
                          if (action != null && !stacked) ...[
                            const SizedBox(width: 12),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: width * .35),
                              child: action,
                            ),
                          ],
                          if (close != null) ...[const SizedBox(width: 8), close],
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}
