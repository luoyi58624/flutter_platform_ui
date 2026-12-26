/// 可编辑视图的公开入口。
library;

export 'view.dart' show Editable, EditableState, EditableInputRules;
export '../../styles/caret.dart' show CaretStyle, CaretBlink;
export 'document/document.dart' show EditableDocument;
export 'document/edit_buffer.dart' show EditableEdit, EditBuffer, editableDiff;
export 'document/flat_document.dart' show FlatDocument;
export 'input/ime_window.dart' show editableImeMaxCodeUnits;
export 'rendering/inline.dart' show EditableInlineRules;
export 'rendering/line.dart' show EditableSpanBuilder;
