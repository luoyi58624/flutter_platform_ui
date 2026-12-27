import 'package:core_widgets/cores.dart' show EditBuffer, FlatDocument;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  EditBuffer create([String text = '']) {
    final buffer = EditBuffer(FlatDocument(text));
    addTearDown(buffer.dispose);
    return buffer;
  }

  test('拼音与前后两次普通输入各为一步，不依靠宿主手动切断历史', () {
    final buffer = create();
    buffer.insertText('I');
    buffer.insertText('D');
    buffer.applyInput(2, 2, 'h', composing: const TextRange(start: 2, end: 3));
    buffer.applyInput(3, 3, 'ao', composing: const TextRange(start: 2, end: 5));
    expect(buffer.undoDepth, 1);
    buffer.applyInput(2, 5, '号');
    buffer.insertText('1');
    buffer.insertText('2');
    expect(buffer.text, 'ID号12');
    for (final expected in ['ID号', 'ID', '']) {
      expect(buffer.undo(), isTrue);
      expect(buffer.text, expected);
    }
    for (final expected in ['ID', 'ID号', 'ID号12']) {
      expect(buffer.redo(), isTrue);
      expect(buffer.text, expected);
    }
  });

  test('撤销后组字：取消恢复反向跨行选区，重做仍指向上次确认的文本', () {
    final buffer = create('前🐟\n尾');
    const reverse = TextSelection(baseOffset: 4, extentOffset: 1);
    buffer.setSelection(reverse);
    buffer.insertText('旧');
    expect(buffer.undo(), isTrue);
    buffer.applyInput(1, 4, 'yu', composing: const TextRange(start: 1, end: 3));
    expect(buffer.canRedo, isFalse);
    expect(buffer.redo(), isFalse);
    expect(buffer.finishImeComposition(commit: false), isTrue);
    expect(buffer.text, '前🐟\n尾');
    expect(buffer.selection, reverse);
    expect(buffer.lineCount, 2);
    expect(buffer.canUndo, isFalse);
    expect(buffer.redo(), isTrue);
    expect(buffer.text, '前旧尾');
  });

  test('原文重新标为候选不等于插入新文字，取消不能误删或生成新历史', () {
    final buffer = create('重庆');
    buffer.applyInput(0, 0, '', composing: const TextRange(start: 0, end: 2));
    buffer.finishImeComposition(commit: false);
    expect(buffer.text, '重庆');
    expect(buffer.undoDepth, 0);
  });

  test('组字时程序撤销只丢弃预编辑，重做不可恢复拼音', () {
    final buffer = create('项目');
    buffer.applyInput(2, 2, 'jihua', composing: const TextRange(start: 2, end: 7));
    expect(buffer.canUndo, isTrue);
    expect(buffer.undo(), isTrue);
    expect(buffer.text, '项目');
    expect(buffer.hasActiveImeComposition, isFalse);
    expect(buffer.redo(), isFalse);
  });

  test('重选原词再组字，首帧同文和中途抵消都保留最初的反向选区', () {
    final buffer = create('前a划后');
    const selection = TextSelection(baseOffset: 3, extentOffset: 2);
    const range = TextRange(start: 2, end: 3);
    buffer.setSelection(selection);
    for (final commit in [false, true]) {
      buffer.applyInput(2, 3, '划', composing: range, selection: const TextSelection.collapsed(offset: 2));
      buffer.applyInput(2, 3, '画', composing: range);
      buffer.applyInput(2, 3, '划', composing: range);
      buffer.applyInput(3, 3, '分', composing: const TextRange(start: 2, end: 4));
      buffer.finishImeComposition(commit: commit);
      if (commit) expect(buffer.undo(), isTrue);
      expect(buffer.text, '前a划后');
      expect(buffer.selection, selection);
      expect(buffer.canUndo, isFalse);
    }
  });

  test('平台确认只改候选末尾，长度限制仍按整次输入计算，保留原文尾部和完整代理对', () {
    final buffer = create('前末');
    buffer.configure(singleLine: true, maxLength: 4);
    buffer.applyInput(1, 1, 'a🐟n', composing: const TextRange(start: 1, end: 5));
    buffer.applyInput(4, 5, '呢');
    expect(buffer.text, '前a末');
    expect(buffer.selection.extentOffset, 2);
    expect(buffer.undo(), isTrue);
    expect(buffer.text, '前末');
    expect(buffer.canUndo, isFalse);
  });

  test('同一段候选只改首尾，取消或撤销都不能留下中间版本', () {
    final buffer = create('abc');
    const range = TextRange(start: 0, end: 3);
    for (final commit in [false, true]) {
      buffer.applyInput(0, 1, 'A', composing: range);
      buffer.applyInput(2, 3, 'C', composing: range);
      expect(buffer.undoDepth, 0);
      buffer.finishImeComposition(commit: commit);
      if (commit) {
        expect(buffer.text, 'AbC');
        expect(buffer.undoDepth, 1);
        expect(buffer.undo(), isTrue);
      }
      expect(buffer.text, 'abc');
    }
  });

  test('候选确认时格式化器接收组字前的真实值，拒绝替换时保留原文和选区', () {
    for (final replace in [true, false]) {
      final buffer = create('125');
      buffer.setSelection(const TextSelection(baseOffset: 2, extentOffset: 1));
      final before = buffer.value;
      final values = <TextEditingValue>[];
      buffer.configure(
        singleLine: true,
        maxLength: null,
        inputFormatters: [
          TextInputFormatter.withFunction((old, next) {
            values.add(old);
            return old;
          }),
        ],
      );
      buffer.applyInput(1, 2, 'han', composing: const TextRange(start: 1, end: 4));
      if (replace) {
        buffer.applyInput(1, 4, '汉');
      } else {
        buffer.finishImeComposition();
      }
      expect(values, [before]);
      expect(buffer.value, before);
      expect(buffer.undoDepth, 0);
    }
  });
}
