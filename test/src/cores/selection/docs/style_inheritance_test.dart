import 'dart:ui' as ui;

import 'package:base_ui/base_ui.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

import '../support/el_test_app.dart';

const _capture = ValueKey('selection-capture');
const _plain = ValueKey('plain');
const _view = ValueKey('view');
const _rich = ValueKey('rich');
const _local = ValueKey('local');
const _desktopBackground = Color(0xff3367d1);
const _desktopForeground = Color(0xffffffff);
const _surface = Color(0xff252932);
const _plainColor = Color(0xffea4567);
const _syntaxFirst = Color(0xff22a766);
const _syntaxLast = Color(0xffee8654);
const _ancestorBackground = Color(0xff494d9b);
const _ancestorForeground = Color(0xfff9e078);
const _updatedBackground = Color(0xff643a7b);
const _updatedForeground = Color(0xfff8afbf);
const _localBackground = Color(0xff426054);
const _localForeground = Color(0xffca96f0);
const _windows = TargetPlatformVariant({TargetPlatform.windows});

Widget _host(Widget child, {ElStyle? selection}) => ElTestApp(
  home: ElView(
    style: ElStyle(alignment: Alignment.topLeft),
    child: RepaintBoundary(
      key: _capture,
      child: ElView(
        style: ElStyle(bgColor: _surface),
        child: ElView(
          style: ElStyle(fontFamily: 'Ahem', fontSize: 20, color: _plainColor, onSelection: selection),
          child: child,
        ),
      ),
    ),
  ),
);

Widget _row(Key key, Widget child) => ElView(
  key: key,
  style: ElStyle(width: 190, height: 48),
  child: ElView(
    style: ElStyle(alignment: Alignment.topLeft),
    child: child,
  ),
);

Future<Map<Key, Set<Color>>> _paintedColors(WidgetTester tester, List<Key> keys) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_capture));
  final bounds = {for (final key in keys) key: tester.getRect(find.byKey(key))};
  final globalOrigin = boundary.localToGlobal(Offset.zero);
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      return bounds.map((key, globalBounds) {
        final rect = globalBounds.shift(-globalOrigin);
        final colors = <Color>{};
        for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
          for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
            final offset = (y * image.width + x) * 4;
            colors.add(
              Color.fromARGB(
                bytes.getUint8(offset + 3),
                bytes.getUint8(offset),
                bytes.getUint8(offset + 1),
                bytes.getUint8(offset + 2),
              ),
            );
          }
        }
        return MapEntry(key, colors);
      });
    } finally {
      image.dispose();
    }
  }))!;
}

Widget _richText(String text) => ElText(
  TextSpan(
    children: [
      TextSpan(
        text: text.substring(0, 3),
        style: const TextStyle(color: _syntaxFirst),
      ),
      TextSpan(
        text: text.substring(3),
        style: const TextStyle(color: _syntaxLast),
      ),
    ],
  ),
);

class _Palette extends ElComponents {
  const _Palette() : super(theme: const {});

  @override
  ElStyle Function(BuildContext) get selectionStyleBuilder =>
      (_) => const ElStyle(bgColor: _desktopBackground, color: _desktopForeground);
}

void main() {
  testWidgets('预设配色同时作用于纯文本和富文本', (tester) async {
    final document = ElSelectionController();
    addTearDown(document.dispose);
    await tester.pumpWidget(
      _host(
        ElComponentProvider(
          components: const _Palette(),
          child: ElDocsSelection(
            controller: document,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _row(
                  _plain,
                  const ElText(
                    'EE FF',
                    style: TextStyle(fontFamily: 'Ahem', fontSize: 20, color: _plainColor),
                  ),
                ),
                _row(_view, const ElView(child: 'GG HH')),
                _row(_rich, _richText('AA BB')),
                _row(_local, _richText('CC DD')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const keys = [_plain, _view, _rich, _local];
    final before = await _paintedColors(tester, keys);
    for (final key in [_plain, _view]) {
      expect(before[key], contains(_plainColor));
    }
    for (final key in [_rich, _local]) {
      expect(before[key], containsAll([_syntaxFirst, _syntaxLast]));
    }

    document.selectAll();
    await tester.pumpAndSettle();

    expect(document.text, 'EE FF\nGG HH\nAA BB\nCC DD');
    final selected = await _paintedColors(tester, keys);
    for (final key in keys) {
      expect(selected[key], containsAll([_desktopBackground, _desktopForeground]), reason: '$key');
      expect(selected[key]!.intersection({_plainColor, _syntaxFirst, _syntaxLast}), isEmpty, reason: '$key');
    }
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('祖先修改 onSelection 后更新已选颜色，后代保留逐项覆盖', (tester) async {
    final document = ElSelectionController();
    final palette = ValueNotifier(const ElStyle(bgColor: _ancestorBackground, color: _ancestorForeground));
    addTearDown(document.dispose);
    addTearDown(palette.dispose);
    late TextStyle inherited;
    await tester.pumpWidget(
      ValueListenableBuilder<ElStyle>(
        valueListenable: palette,
        builder: (context, selection, child) => _host(child!, selection: selection),
        child: ElDocsSelection(
          controller: document,
          child: Builder(
            builder: (context) {
              inherited = ElView.of(context).selectionStyle;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _row(
                    _plain,
                    const ElView(
                      style: ElStyle(onSelection: ElStyle(bgColor: _localBackground)),
                      child: ElText(
                        'EE FF',
                        style: TextStyle(fontFamily: 'Ahem', fontSize: 20, color: _plainColor),
                      ),
                    ),
                  ),
                  _row(
                    _view,
                    const ElView(
                      style: ElStyle(onSelection: ElStyle(color: _localForeground)),
                      child: 'GG HH',
                    ),
                  ),
                  _row(_rich, _richText('AA BB')),
                  _row(
                    _local,
                    ElView(
                      style: const ElStyle(onSelection: ElStyle(color: _localForeground)),
                      child: _richText('CC DD'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(inherited.backgroundColor, _ancestorBackground);
    expect(inherited.color, _ancestorForeground);
    document.selectAll();
    await tester.pumpAndSettle();

    const keys = [_plain, _view, _rich, _local];
    final selected = await _paintedColors(tester, keys);
    expect(selected[_plain], containsAll([_localBackground, _ancestorForeground]));
    expect(selected[_view], containsAll([_ancestorBackground, _localForeground]));
    expect(selected[_rich], containsAll([_ancestorBackground, _ancestorForeground]));
    expect(selected[_local], containsAll([_ancestorBackground, _localForeground]));

    palette.value = const ElStyle(bgColor: _updatedBackground, color: _updatedForeground);
    await tester.pumpAndSettle();

    expect(document.text, 'EE FF\nGG HH\nAA BB\nCC DD');
    expect(inherited.backgroundColor, _updatedBackground);
    expect(inherited.color, _updatedForeground);
    final updated = await _paintedColors(tester, keys);
    expect(updated[_plain], containsAll([_localBackground, _updatedForeground]));
    expect(updated[_view], containsAll([_updatedBackground, _localForeground]));
    expect(updated[_rich], containsAll([_updatedBackground, _updatedForeground]));
    expect(updated[_local], containsAll([_updatedBackground, _localForeground]));
  }, variant: _windows);
}
