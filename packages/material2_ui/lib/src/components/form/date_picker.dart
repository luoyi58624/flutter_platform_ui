import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show DatePicker, DatePickerState, PickerFieldState, PickerSession;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart'
    as material
    show
        Icons,
        CalendarDatePicker,
        GregorianCalendarDelegate,
        DatePickerThemeData,
        DatePickerTheme,
        Material,
        MaterialType,
        Theme,
        ThemeData,
        MaterialLocalizations,
        DefaultMaterialLocalizations;

import '../../commons/contrast.dart';
import '../../theme.dart';
import '../feedback/dialog.dart';
import '../feedback/dialog_confirm.dart';
import 'input_appearance.dart';
import 'picker_appearance.dart';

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
    final body = Scroll.single(
      primary: false,
      viewportDecorator: (context, viewport) => LayoutBuilder(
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
      child: session.build((context, _) => buildPanel(context, session)),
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
    final overlay = WidgetStateProperty.resolveWith<Color?>((states) {
      final alpha = states.contains(WidgetState.pressed) || states.contains(WidgetState.focused)
          ? .12
          : states.contains(WidgetState.hovered)
          ? .08
          : 0.0;
      if (alpha == 0) return null;
      final tint = states.contains(WidgetState.selected) ? (onAccent == vars.black ? vars.white : vars.black) : ink;
      return tint.withValues(alpha: alpha);
    });
    // M2 默认年份网格没有提供禁用色或非本年的选中态，不能把补齐网格的年份画成可选。
    final yearInk = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.selected)) return onAccent;
      return states.contains(WidgetState.disabled) ? ink.withValues(alpha: .38) : ink;
    });
    final (:first, :last) = bounds(session.initial);
    // Material 会重建文字主题。保留宿主的字体链，否则离线 Web 的年月和星期会退回缺字框。
    final text = vars.textStyle;
    final base = material.ThemeData(
      brightness: vars.isDark ? .dark : .light,
      useMaterial3: false,
      fontFamily: text.fontFamily,
      fontFamilyFallback: text.fontFamilyFallback,
    );
    // 只给月历提供 Material 主题，沿用年份切换、翻页、键盘与读屏导航。
    Widget calendar = material.Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(primary: accent, onPrimary: onAccent, surface: surface, onSurface: ink),
      ),
      child: material.Material(
        type: material.MaterialType.transparency,
        child: SizedBox(
          height: 340,
          child: LayoutBuilder(
            builder: (context, box) {
              // M2 月历会为翻页、下拉箭头和左右留白预留 108 + 24 + 36 像素。
              // 只约束月历内部字号，不缩小七列网格与翻页热区。两位数在圆点内左右留白，
              // 且保持年份三列布局，避免窄屏切成两列后把初始选中年份推到视口以外。
              final room = box.maxWidth - 168;
              final cell = (box.maxWidth - 16) / 7;
              final maxScale = ((cell - 4) / 24).clamp(1.0, 1.5);
              final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: maxScale).scale(14) / 14;
              final chinese = Localizations.localeOf(context).languageCode == 'zh';
              final numeric = labels == null || room < (chinese ? 72 : 126) * scale;
              final fontSize = (room / (numeric ? 4.6 : 6.2) / scale).clamp(6.0, 14.0);
              final yearSize = ((box.maxWidth - 48) / 3 / 4 / scale).clamp(10.0, 16.0);
              return material.DatePickerTheme(
                data: material.DatePickerThemeData(
                  toggleButtonTextStyle: base.textTheme.titleSmall?.copyWith(fontSize: fontSize),
                  dayOverlayColor: overlay,
                  yearStyle: base.textTheme.bodyLarge?.copyWith(fontSize: yearSize),
                  yearForegroundColor: yearInk,
                  yearBackgroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected) ? accent : null,
                  ),
                  yearOverlayColor: overlay,
                ),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: maxScale,
                  child: material.CalendarDatePicker(
                    initialDate: day,
                    calendarDelegate: numeric ? const _NumericCalendar() : const material.GregorianCalendarDelegate(),
                    firstDate: first,
                    lastDate: last,
                    // 月份切换时，Material 只按 predicate 延续同一天的焦点；
                    // 边界月的灰色日期没有可聚焦节点，必须显式排除。
                    selectableDayPredicate: min == null && max == null
                        ? null
                        : (candidate) => !candidate.isBefore(first) && !candidate.isAfter(last),
                    onDateChanged: session.select,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    if (labels == null) {
      calendar = Localizations.override(
        context: context,
        delegates: [material.DefaultMaterialLocalizations.delegate],
        // 默认本地化是英文，不能用它的 LTR 覆盖宿主已经指定的 RTL。
        child: Directionality(textDirection: Directionality.of(context), child: calendar),
      );
    }
    return _CalendarNavigation(
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [if (!side) _header(context, day), calendar],
      ),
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

/// 月历按方向键时直接转移日期焦点，不经过 Tab 的自动显露。
/// 仅在本层持焦期间跟随焦点变化，不监听点击或持续纠正用户主动滚动。
class _CalendarNavigation extends StatefulWidget {
  const _CalendarNavigation({required this.child});
  final Widget child;

  @override
  State<_CalendarNavigation> createState() => _CalendarNavigationState();
}

class _CalendarNavigationState extends State<_CalendarNavigation> {
  final _scope = FocusNode(canRequestFocus: false);

  void _listen(bool active) {
    final manager = FocusManager.instance;
    if (active) {
      manager.addListener(_reveal);
      _reveal();
    } else {
      manager.removeListener(_reveal);
    }
  }

  void _reveal() {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || !_scope.hasFocus || FocusManager.instance.highlightMode == .touch) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scope.hasFocus || !focus.hasPrimaryFocus) return;
      final day = focus.context?.findRenderObject();
      if (day == null || !day.attached) return;
      // 跳过网格和正在翻页的横向视口，纵向只挪到当前日期完整可见。
      context.findRenderObject()?.showOnScreen(descendant: day, rect: day.paintBounds.inflate(3));
    });
  }

  /// 只从日历网格内部翻页。沿用月历自己的可选范围、焦点和翻月公告，不修改草稿。
  KeyEventResult _page(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final next = const SingleActivator(LogicalKeyboardKey.pageDown).accepts(event, keyboard);
    if (!next && !const SingleActivator(LogicalKeyboardKey.pageUp).accepts(event, keyboard)) return .ignored;
    final target = FocusManager.instance.primaryFocus?.context;
    if (target == null) return .ignored;
    final pages = Scrollable.maybeOf(target, axis: .horizontal)?.widget.controller;
    if (pages is! PageController || !pages.hasClients) return .ignored;
    final position = pages.position;
    if (!position.isScrollingNotifier.value && (next ? position.extentAfter > 0 : position.extentBefore > 0)) {
      pages.animateToPage(
        pages.page!.round() + (next ? 1 : -1),
        duration: const Duration(milliseconds: 200),
        curve: Curves.ease,
      );
    }
    return .handled;
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_reveal);
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _scope,
    canRequestFocus: false,
    includeSemantics: false,
    onFocusChange: _listen,
    onKeyEvent: _page,
    child: widget.child,
  );
}

/// 无 Material 本地化或空间不足时用字段的数字格式，保留完整年月。
class _NumericCalendar extends material.GregorianCalendarDelegate {
  const _NumericCalendar();

  @override
  String formatMonthYear(DateTime date, material.MaterialLocalizations localizations) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';
}

class _M2DatePickerState extends DatePickerState {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, super.build);
}
