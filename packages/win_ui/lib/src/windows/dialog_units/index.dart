import 'package:core_widgets/base_widgets.dart' show Button, GroupBox, GroupBoxThemeData, Tokens;
import 'package:core_widgets/cores.dart' show Div, Positioned, Stack, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../components/skin/index.dart';
import '../dialog/index.dart';

/// 经典对话框横向每 4 个单位对应字母表平均字宽，纵向每 8 个单位对应一行字高。
/// 按系统字体测得的整数度量分别换算边界，不把 96 DPI 的控件间距直接乘缩放倍数。
class DialogUnits(final double dpi, final int width, final int height) {
  factory DialogUnits.of(BuildContext context) {
    final scale = MediaQuery.devicePixelRatioOf(context);
    final (x, y) = switch (scale) {
      1 => (7, 17),
      1.25 => (9, 20),
      1.5 => (11, 24),
      1.75 => (13, 28),
      2 => (14, 31),
      _ => ((7.3 * scale).round().clamp(1, 1000), (16 * scale).round().clamp(1, 2000)),
    };
    return .new(scale, x, y);
  }

  double x(int n) => (n * width / 4).round() / dpi;
  double y(int n) => (n * height / 8).round() / dpi;
  double get editHeight => y(10) + (dpi < 1.5 ? 3 / dpi : 0);

  /// 经典系统对话框的纸面。分组标题在当前纸面上遮盖边线，各布局不用再逐层传递背景色。
  Style surface(ControlSkin skin) {
    final paper = skin.contrast ? skin.paper : Color(skin.dark ? 0xff202020 : 0xfff0f0f0);
    return .new(
      bgColor: paper,
      fontSize: skin.controlFontSize,
      color: skin.controlInk,
      vars: {Tokens.groupBox: GroupBoxThemeData(titleStyle: .new(bgColor: paper))},
    );
  }

  /// 标准 12 DLU 单行 EDIT。EM_GETRECT 量到的左、上、右留白为固定物理像素，
  /// 正文和选区只占一行系统字高，多余空间在下方，而不是把文字在整个框里居中。
  Style get editStyle => .new(
    minHeight: 0,
    height: y(12),
    lineHeight: height / (12 * dpi),
    padding: .fromLTRB(4 / dpi, 3 / dpi, 5 / dpi, (y(12) - (height + 3) / dpi).clamp(0.0, double.infinity)),
  );

  /// 控件的左上角和尺寸按各自的 DLU 单独取整，避免缩放后使相邻编辑框错位。
  Widget slot(int left, int top, int w, Widget child, {int? h}) =>
      Positioned(left: x(left), top: y(top), width: x(w), height: h == null ? null : y(h), child: child);

  /// 确认按钮蓝框只表示默认动作，不夺走编辑框的焦点。
  Style buttonStyle(ControlSkin skin, {int columns = 48, bool primary = false}) => .new(
    minWidth: 0,
    minHeight: 0,
    // Win32 按钮的可见外框比模板边界向内缩一个物理像素。
    margin: .all(1 / dpi),
    width: x(columns) - 2 / dpi,
    height: y(14) - 2 / dpi,
    padding: .zero,
    border: primary ? .all(borderWidth: 2, borderColor: skin.hotEdge) : null,
  );
}

/// 页面设置和打印共用的窗口。按原生对话框单位排版；空间不足时改为单列，
/// 保留滚动、默认命令与键盘可达性，不强行缩小系统文字。
class const PaperDialog({
  super.key,
  required final String title,
  required final int columns,
  required final int rows,
  required final int okLeft,
  required final int cancelLeft,
  required final int buttonTop,
  required final VoidCallback? onAccept,
  required final List<Widget> Function(DialogUnits metrics) desktop,
  required final List<Widget> Function() flow,
  final String? error,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final d = DialogUnits.of(context);
    final size = MediaQuery.textScalerOf(context).scale(12);
    return WinDialog(
      title: title,
      padding: .zero,
      child: Div(
        style: d.surface(skin),
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = skin.classic && size <= 12.1 && box.maxWidth + .1 >= d.x(columns);
            final ok = Button(
              disabled: onAccept == null,
              onTap: (_) => onAccept?.call(),
              child: '确定',
              style: compact ? d.buttonStyle(skin, primary: onAccept != null) : null,
            );
            final cancel = Button(
              child: '取消',
              onTap: (_) {
                if (context.mounted && ModalRoute.isCurrentOf(context) == true) Navigator.pop(context);
              },
              style: compact ? d.buttonStyle(skin) : null,
            );
            final problem = error == null
                ? null
                : Text(
                    error!,
                    style: .new(color: skin.contrast ? skin.ink : .new(skin.dark ? 0xffffb1a8 : 0xffae2016)),
                  );
            if (!compact) {
              return Padding(
                padding: const .all(14),
                child: Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .stretch,
                  spacing: 10,
                  children: [
                    ...flow(),
                    ?problem,
                    Wrap(alignment: .end, spacing: 8, runSpacing: 8, children: [ok, cancel]),
                  ],
                ),
              );
            }
            return SizedBox(
              height: d.y(rows),
              child: Stack(
                children: [
                  ...desktop(d),
                  if (problem != null) d.slot(8, buttonTop + 2, okLeft - 12, problem),
                  d.slot(okLeft, buttonTop, 48, ok),
                  d.slot(cancelLeft, buttonTop, 48, cancel),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 分组标题只遮盖自身所在的顶线，输入框在后续插槽中参与正常命中。
  static Widget frame(String title) => GroupBox(
    title: title,
    style: const .new(
      vars: {Tokens.groupBox: GroupBoxThemeData(contentStyle: .new(padding: .zero))},
    ),
    child: const SizedBox.shrink(),
  );

  static Widget group(String title, List<Widget> children) => GroupBox(
    title: title,
    child: Column(mainAxisSize: .min, crossAxisAlignment: .stretch, spacing: 8, children: children),
  );
}
