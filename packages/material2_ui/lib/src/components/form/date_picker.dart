import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show DatePicker, DatePickerState, PickerFieldState, PickerSession;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, KeyRepeatEvent;
import 'package:material_ui/material_ui.dart' as material show Icons, MaterialLocalizations;

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../theme.dart';
import '../basic/icon_button.dart';
import '../feedback/dialog.dart';
import '../feedback/dialog_confirm.dart';
import 'input_appearance.dart';
import 'picker_appearance.dart';

part 'calendar.dart';

/// Material 2 日期字段：200 宽输入卡面、主色标题与 M2 月历。确认才写回业务值。
class M2DatePicker extends DatePicker {
  M2DatePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.focusNode,
    super.placeholder,
    super.semanticLabel,
    super.style,
    this.themeData,
    this.error = false,
  });

  /// 与文本、数值及其他选择字段共用填充/描边配置。
  final M2InputThemeData? themeData;

  /// 外部错误只改变描边，不创建额外的错误文案。
  final bool error;

  @override
  Widget buildTrigger(BuildContext context, PickerFieldState<DateTime> state) => PickerAppearance.build(
    context,
    state,
    icon: material.Icons.date_range,
    style: style,
    themeData: themeData,
    error: error,
  );

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<DateTime> session) async {
    final labels = Localizations.of<material.MaterialLocalizations>(context, material.MaterialLocalizations);
    final zh = Localizations.maybeLocaleOf(context)?.languageCode == 'zh';
    final body = Scroll(
      primary: false,
      builder: (context, viewport) => LayoutBuilder(
        builder: (context, box) {
          // 短横屏把草稿移到侧边。始终保留同一滚动视口与月历，避免旋转重置浏览月份。
          final width = (box.maxWidth - 304).clamp(0.0, 152.0);
          final side = width >= 112 && box.maxHeight < 440;
          return _CalendarLayout(
            side: side,
            child: Row(
              children: [
                if (side)
                  SizedBox(
                    width: width,
                    height: box.maxHeight.clamp(0.0, 340.0),
                    child: ValueListenableBuilder<DateTime>(
                      valueListenable: session,
                      builder: (context, date, _) => _header(context, date, side: true),
                    ),
                  ),
                Expanded(child: viewport),
              ],
            ),
          );
        },
      ),
      children: [session.build((context, _) => buildPanel(context, session))],
    );
    final accepted = await M2Dialog.show<bool>(
      context,
      builder: (context) {
        final size = MediaQuery.sizeOf(context);
        return M2DialogConfirm(
          style: Style(maxWidth: size.width > size.height && size.height < 520 ? 480 : 328),
          cancelText: labels?.cancelButtonLabel ?? (zh ? '取消' : 'CANCEL'),
          confirmText: labels?.okButtonLabel ?? (zh ? '确定' : 'OK'),
          child: body,
        );
      },
    );
    return accepted == true;
  }

  Widget _header(BuildContext context, DateTime day, {bool side = false}) {
    final header = PickerAppearance.header(Div.of(context));
    final labels = Localizations.of<material.MaterialLocalizations>(context, material.MaterialLocalizations);
    final caption = Div(
      style: const Style(maxLines: 1, softWrap: false),
      child: labels?.formatMediumDate(day) ?? format(day),
    );
    return Div(
      style: Style(
        bgColor: header.background,
        color: header.ink,
        minHeight: side ? null : 100,
        direction: Directionality.of(context),
        alignment: side ? Alignment.center : AlignmentDirectional.centerStart,
        padding: side ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6) : const EdgeInsets.all(24),
        fontSize: 28,
      ),
      child: FittedBox(
        fit: .scaleDown,
        child: side && labels != null
            ? Column(
                mainAxisSize: .min,
                children: [
                  Div(style: const Style(fontSize: 22), child: labels.formatYear(day)),
                  caption,
                ],
              )
            : caption,
      ),
    );
  }

  @override
  Widget buildPanel(BuildContext context, PickerSession<DateTime> session) {
    final vars = Div.of(context);
    final day = session.value;
    final labels = Localizations.of<material.MaterialLocalizations>(context, material.MaterialLocalizations);
    final side = context.dependOnInheritedWidgetOfExactType<_CalendarLayout>()?.side ?? false;
    final surface = vars.currentBgColor;
    final ink = M2Contrast.readableInk(vars.currentColor, surface);
    // 同一主色用于选中圆点和“今天”的小号数字。按叠加交互底色后的小字校正，
    // 使选中态再叠悬停色时也能与日历底色区分。
    final primary = Color.alphaBlend(vars.primary, surface);
    final accent = M2Contrast.readableInk(primary, Color.alphaBlend(ink.withValues(alpha: .12), surface));
    final onAccent = PickerAppearance.onColor(vars, accent);
    final (:first, :last) = bounds(session.initial);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (!side) _header(context, day),
        _Calendar(
          key: const ValueKey('m2-calendar'),
          first: first,
          last: last,
          selected: day,
          onSelect: session.select,
          labels: labels,
          ink: ink,
          accent: accent,
          onAccent: onAccent,
          shade: onAccent == vars.black ? vars.white : vars.black,
        ),
      ],
    );
  }

  @override
  DatePickerState createState() => _M2DatePickerState();
}

class _CalendarLayout extends InheritedWidget {
  const _CalendarLayout({required this.side, required super.child});

  final bool side;

  @override
  bool updateShouldNotify(_CalendarLayout oldWidget) => side != oldWidget.side;
}

class _M2DatePickerState extends DatePickerState {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, super.build);
}
