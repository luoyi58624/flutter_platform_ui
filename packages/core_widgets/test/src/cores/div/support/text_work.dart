import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../../support/layout.dart';
import 'div_test_api.dart' show ParagraphLayout, RenderDivBinding, TextEngine, TextPaintInput, defaultTextAccessibility;

/// 文本功能测试与性能基准共用相同的测量输入、媒体环境和宿主尺寸。
abstract final class TextWork {
  /// 跨包基准只需识别文字参与者，不转导渲染层的帧写入能力。
  static TextEngine? engineOf(RenderDiv box) => switch (box.content) {
    TextEngine engine => engine,
    _ => null,
  };

  /// 只统计真实的主排版调用，不由宿主布局或文字配置次数推算。没有文字时返回 null。
  static int? primaryLayouts(RenderDiv box) => engineOf(box)?.painterForTest.debugLayoutCount;

  /// 按宿主已提交的样式构造无额外缩放的排版输入。
  static TextPaintInput input(RenderDiv host) => (
    style: host.committedResolvedStyle,
    textDirection: host.committedResolvedStyle.inheritedBox.direction ?? TextDirection.ltr,
    textScaler: TextScaler.noScaling,
    locale: null,
    contentOrigin: Offset.zero,
    accessibility: defaultTextAccessibility,
    strutStyle: null,
    textWidthBasis: TextWidthBasis.parent,
    textHeightBehavior: null,
  );

  /// 挂载尺寸固定的文本宿主，允许逐项改变文本环境。
  static Widget scene(
    Key key, {
    Object? text,
    Color color = const Color(0xff333333),
    double fontSize = 14,
    double scale = 1,
    bool rtl = false,
    bool bold = false,
    Locale? locale,
  }) => Directionality(
    textDirection: .ltr,
    child: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale), boldText: bold),
      child: TestFrame(
        alignment: .topLeft,
        child: Div(
          key: key,
          style: Style(
            width: 240,
            height: 60,
            color: color,
            fontSize: fontSize,
            direction: rtl ? .rtl : .ltr,
            textOptions: TextOptions(locale: locale ?? (rtl ? Locale('zh', 'CN') : Locale('en', 'US'))),
          ),
          child: text,
        ),
      ),
    ),
  );
}

/// 记录文字替换引起的选区注册同步，不改变引擎行为。
class ObservedTextEngine extends TextEngine {
  ObservedTextEngine(super.host);

  /// 最近一次清零后的同步调用次数。
  int syncCalls = 0;

  @override
  void syncSelectionParticipation() {
    syncCalls++;
    super.syncSelectionParticipation();
  }
}
