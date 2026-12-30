import 'package:core_widgets/cores.dart' show EditBuffer, FlatDocument;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  EditBuffer create([String text = '']) {
    final buffer = EditBuffer(FlatDocument(text));
    addTearDown(buffer.dispose);
    return buffer;
  }

  test('连续输入和独立样式共用历史；快照在正文通知前还原，不改字的操作不发文字通知', () {
    final buffer = create('a');
    var style = 0;
    var captures = 0;
    final updates = <(String, int)>[];
    final textUpdates = <(String, int)>[];
    buffer.captureHistoryState = () {
      final copy = style;
      captures++;
      return () => style = copy;
    };
    buffer.onReplaced = (_) => style++;
    buffer.addListener(() => updates.add((buffer.text, style)));
    buffer.textChanges.addListener(() => textUpdates.add((buffer.text, style)));
    buffer.insertText('b');
    buffer.insertText('c');
    expect(captures, 1);
    expect(buffer.changeHistoryState(() => style = 42), isTrue);
    expect(buffer.docRevision, 2);
    buffer.insertText('d');
    expect(buffer.undoDepth, 3);
    expect(captures, 3);
    for (var i = 0; i < 3; i++) {
      expect(buffer.undo(), isTrue);
    }
    for (var i = 0; i < 3; i++) {
      expect(buffer.redo(), isTrue);
    }
    expect(updates, [
      ('ab', 1),
      ('abc', 2),
      ('abc', 42),
      ('abcd', 43),
      ('abc', 42),
      ('abc', 2),
      ('a', 0),
      ('abc', 2),
      ('abc', 42),
      ('abcd', 43),
    ]);
    expect(textUpdates, [('ab', 1), ('abc', 2), ('abcd', 43), ('abc', 42), ('a', 0), ('abc', 2), ('abcd', 43)]);
    buffer.undo();
    buffer.changeHistoryState(() => style = 99);
    expect(buffer.canRedo, isFalse);
    buffer.reset(FlatDocument('新正文'));
    expect(buffer.canUndo, isFalse);
  });

  test('取消、确认和原文抵消都按最初的组字边界恢复样式，不能在组字中插入样式操作', () {
    final buffer = create('原文');
    var style = '黑体';
    expect(buffer.changeHistoryState(() => style = '误改'), isFalse);
    buffer.captureHistoryState = () {
      final before = style;
      return () => style = before;
    };
    buffer.onReplaced = (_) => style = '新字';
    for (final action in ['cancel', 'same', 'commit']) {
      buffer.applyInput(0, 2, 'p', composing: const .new(start: 0, end: 1));
      buffer.applyInput(1, 1, 'in', composing: const .new(start: 0, end: 3));
      expect(buffer.changeHistoryState(() => style = '误改'), isFalse);
      expect(style, '新字');
      if (action == 'cancel') {
        buffer.finishImeComposition(commit: false);
      } else if (action == 'same') {
        buffer.applyInput(0, 3, '原文');
      } else {
        buffer.applyInput(0, 3, '拼');
        expect(style, '新字');
        expect(buffer.undo(), isTrue);
      }
      expect(buffer.text, '原文');
      expect(style, '黑体');
      expect(buffer.canUndo, isFalse);
    }
    expect(buffer.redo(), isTrue);
    expect((buffer.text, style), ('拼', '新字'));
  });

  test('同组插入后立即删除，撤销记录抵消也恢复样式；外部覆盖丢弃旧快照', () {
    final buffer = create();
    var n = 0;
    buffer.captureHistoryState = () {
      final before = n;
      return () => n = before;
    };
    buffer.onReplaced = (_) => n++;
    buffer.insertText('a');
    buffer.applyInput(0, 1, '');
    expect(n, 0);
    expect(buffer.undoDepth, 0);
    buffer.insertText('b');
    buffer.replaceRange(0, 1, 'c', addToHistory: false);
    expect(n, 2);
    expect(buffer.canUndo, isFalse);
  });

  test('输入分组抵消不能重新打开上一组，重做仍按原边界回放', () {
    final buffer = create();
    buffer.insertText('a ');
    buffer.insertText('b');
    buffer.applyInput(2, 3, '');
    buffer.insertText('c');
    expect(buffer.undoDepth, 2);
    buffer.undo();
    expect(buffer.text, 'a ');
    buffer.undo();
    expect(buffer.text, isEmpty);
    buffer.redo();
    buffer.redo();
    expect(buffer.text, 'a c');
  });

  test('连续替换向两侧扩展，只交换本组原文与最终正文', () {
    final buffer = create('012345');
    buffer.applyInput(2, 4, 'abc');
    buffer.applyInput(1, 3, 'x');
    buffer.applyInput(3, 5, 'y');
    expect(buffer.text, '0xby5');
    expect(buffer.undoDepth, 1);
    for (var i = 0; i < 2; i++) {
      buffer.undo();
      expect(buffer.text, '012345');
      buffer.redo();
      expect(buffer.text, '0xby5');
    }
  });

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
