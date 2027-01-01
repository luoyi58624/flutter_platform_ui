part of 'index.dart';

/// 确认式字段复用基础层的会话失效、焦点和输入法交接；不额外缓存一份业务值。
mixin IosPickerSheet<T extends Object> on PickerFieldState<T> {
  /// 日历与调色器需要完整的打开高度。
  bool get openLarge => false;

  /// 业务仅提供通用标题或选项外观时，不丢失平台面板设置。
  late IosPickerThemeData themeData;

  @override
  Widget build(BuildContext context) {
    // Sheet 可以在字段退场后重建，不能在面板里重新查找字段的祖先。
    themeData = ._of(context, widget.style);
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    return buildTrigger(
      context,
      style: Style(
        minHeight: 42,
        padding: const .symmetric(horizontal: 13, vertical: 7),
        borderRadius: .circular(skin.fieldRadius),
        bgColor: vars.textColor.withValues(alpha: .065),
        fontSize: 17,
        color: value == null ? vars.textColor.withValues(alpha: .6) : vars.primary,
        maxLines: 1,
        textOverflow: .ellipsis,
        alignment: .center,
        userSelect: .none,
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onDisabled: const .new(opacity: .4),
        onTap: const .new(opacity: .62),
        onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
      ).merge(widget.style),
    );
  }

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<T> session) async {
    final cancelText = widget.cancelText ?? '取消';
    final confirmText = widget.confirmText ?? '完成';
    final accepted = await IosSheet.show<bool>(
      context,
      detents: const {.medium, .large},
      initialDetent: openLarge ? .large : .medium,
      barrierLabel: cancelText,
      builder: (context) => Column(
        children: [
          Padding(
            padding: const .fromLTRB(12, 0, 12, 6),
            child: Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                Flexible(
                  child: Button(onTap: (_) => IosSheet.pop(context, false), child: cancelText),
                ),
                Flexible(
                  child: Button(variant: .flat, onTap: (_) => IosSheet.pop(context, true), child: confirmText),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const .symmetric(horizontal: 10),
              child: session.build((context, _) {
                final content = buildPanel(context, session);
                // 月历保留完整网格；滚轮由实际可用高度决定中心线，不能先按五行布局再裁掉下半部。
                return openLarge ? Scroll(primary: false, children: [content]) : Center(child: content);
              }),
            ),
          ),
        ],
      ),
    );
    return accepted == true;
  }
}
