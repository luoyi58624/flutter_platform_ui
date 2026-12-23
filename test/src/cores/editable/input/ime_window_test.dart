import 'package:base_ui/base_ui.dart' show editableImeMaxCodeUnits;
import 'package:base_ui/src/cores/editable/document/edit_buffer.dart';
import 'package:base_ui/src/cores/editable/document/flat_document.dart';
import 'package:base_ui/src/cores/editable/input/ime_window.dart' show ImeWindow;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('跨行反向选区只同步活动端附近的行，不改变真实选区', () {
    final text = List.filled(80, 'a').join('\n');
    final selection = TextSelection(baseOffset: text.length, extentOffset: 40);
    final buffer = EditBuffer(FlatDocument(text), selection: selection);
    addTearDown(buffer.dispose);

    final window = buffer.imeSelectionWindow();
    expect(window.start, lessThanOrEqualTo(selection.extentOffset));
    expect(window.end, greaterThan(selection.extentOffset));
    expect(window.textInside(text).split('\n').length, lessThanOrEqualTo(32));
    expect(buffer.selection, selection);
  });

  test('超长单行的同步窗口不能截断边缘的代理对', () {
    final text = '${'a' * (editableImeMaxCodeUnits - 1)}🐟尾';
    final buffer = EditBuffer(FlatDocument(text), selection: TextSelection.collapsed(offset: 0));
    addTearDown(buffer.dispose);

    expect(buffer.imeSelectionWindow(), TextRange(start: 0, end: editableImeMaxCodeUnits - 1));
  });

  test('活动组字超过同步预算时仍保留完整候选', () {
    final buffer = EditBuffer(FlatDocument('前后'));
    addTearDown(buffer.dispose);
    final candidate = '字' * (editableImeMaxCodeUnits + 1);
    final composing = TextRange(start: 1, end: 1 + candidate.length);
    buffer.applyInput(1, 1, candidate, composing: composing);

    expect(buffer.imeSelectionWindow(), composing);
    expect(buffer.composing, composing);
  });
}
