part of 'core.dart';

/// 文档参与者的内容种类，供内部命中与诊断使用。
enum SelectionContentKind { text, image }

enum LongPressSelection { word, paragraph }

typedef SelectionMagnifierFocus = ({double caretX, SelectionLineGeometry line});
