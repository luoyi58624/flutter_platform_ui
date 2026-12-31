import 'package:flutter_test/flutter_test.dart';

import 'package:flutter/widgets.dart';

import '../support/div_test_api.dart';

class _DamageHost extends RenderDiv {
  _DamageHost() : super.resolved(.initial);

  int layouts = 0;
  int paints = 0;

  @override
  void markNeedsLayout() {
    layouts++;
    super.markNeedsLayout();
  }

  @override
  void markNeedsPaint() {
    paints++;
    super.markNeedsPaint();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('字段行为与实际 damage 路由', () {
    for (final (field, style, layouts, paints, inherited) in <(TransitionField, Style, int, int, bool)>[
      (.color, const .new(color: .new(0xffff0011)), 0, 1, true),
      (.fontSize, const .new(fontSize: 27), 1, 0, true),
      (.cursor, const .new(cursor: SystemMouseCursors.click), 0, 0, true),
      (.width, const .new(width: 100), 1, 0, false),
      (.bgColor, const .new(bgColor: .new(0xffaa1133)), 0, 1, false),
      (.textOverflow, const .new(textOverflow: .ellipsis), 1, 1, false),
    ]) {
      test('${field.name} 的布局、绘制和继承相互独立', () {
        expect(field.affectsLayout, layouts != 0);
        expect(field.affectsPaint, paints != 0);
        expect(field.isInherited, inherited);
        final host = _DamageHost();
        addTearDown(host.dispose);
        host.layouts = host.paints = 0;
        host.applyStyle(StyleEngin.resolveWith(style, brightness: .light, breakpointWidth: 800));
        expect(host.layouts, layouts);
        expect(host.paints, paints);
      });
    }

    test('多字段同时影响布局与绘制，每个通道只通知一次', () {
      final host = _DamageHost();
      addTearDown(host.dispose);
      host.layouts = host.paints = 0;
      host.applyStyle(
        const .new(
          box: .new(width: .pixels(50), height: .pixels(30), bgColor: .new(0xff11aa33)),
        ),
      );
      expect(host.layouts, 1);
      expect(host.paints, 1);
    });

    test('空变化不会触发布局或绘制', () {
      final host = _DamageHost();
      addTearDown(host.dispose);
      host.layouts = host.paints = 0;
      host.applyStyle(ResolvedStyle.initial.copyWith());
      expect(host.layouts, 0);
      expect(host.paints, 0);
    });
  });
}
