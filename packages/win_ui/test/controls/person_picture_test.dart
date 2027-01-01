import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  testWidgets('圆形用户头像提取字素，不拆开 emoji，有图时不再画姓名', (t) async {
    await t.pumpWidget(
      WinStage.build(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WinPersonPicture(name: '刘同学'),
            WinPersonPicture(name: 'albert de Rosa'),
            WinPersonPicture(name: '👩‍💻 设'),
            WinPersonPicture(
              name: 'test',
              image: ColoredBox(color: Color(0xff0088cc)),
            ),
            WinPersonPicture(name: '成员', group: true),
          ],
        ),
        scale: 2,
      ),
    );
    await t.pumpAndSettle();
    expect(find.winText('刘'), findsOne);
    expect(find.winText('AR'), findsOne);
    expect(find.winText('👩‍💻设'), findsOne);
    expect(find.winText('T'), findsNothing);
    final portraits = find.byWidgetPredicate(
      (w) => w is Div && w.semantics?.properties.image == true && w.style?.clipBehavior == .antiAlias,
    );
    expect(portraits, findsNWidgets(5));
    for (final face in t.widgetList<Div>(portraits)) {
      final style = face.style!;
      expect(style.width, style.height);
      expect(style.borderRadius, BorderRadius.circular((style.width! as double) / 2));
    }
    for (final label in ['刘同学', 'albert de Rosa', '👩‍💻 设', 'test', '成员']) {
      expect(find.semantics.byLabel(label), findsOne);
    }
    expect(find.semantics.byLabel('AR'), findsNothing);
    expect(t.widget<WinIcon>(find.byType(WinIcon)).symbol, WinSymbol.people);
  });

  testWidgets('数字徽章覆盖但不替换宿主，零值隐藏且大数显示上限', (t) async {
    final count = ValueNotifier<int?>(0);
    addTearDown(count.dispose);
    await t.pumpWidget(
      WinStage.build(
        Center(
          child: ValueListenableBuilder(
            valueListenable: count,
            builder: (_, value, child) => Badge(value: value, isDot: value == null, max: 9, child: child),
            child: const WinPersonPicture(size: 32),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final host = t.element(find.byType(WinPersonPicture));
    Finder countLabel(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
    expect(countLabel('0'), findsNothing);
    for (final v in [5, 13, null, 0]) {
      count.value = v;
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(Badge)), const Size.square(32));
      expect(t.element(find.byType(WinPersonPicture)), same(host));
      expect(countLabel('9+'), v == 13 ? findsOne : findsNothing);
      expect(countLabel('5'), v == 5 ? findsOne : findsNothing);
    }
  });
}
