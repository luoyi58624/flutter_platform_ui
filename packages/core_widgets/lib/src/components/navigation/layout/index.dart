import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../../app/index.dart' show Tokens;
import '../../basic/button/button.dart' show Button;
import '../../basic/card/card.dart' show Card;
import '../scaffold.dart' show Scaffold;

part 'app_bar.dart';
part 'app_bar_style.dart';
part 'bottom_tab_bar.dart';
part 'bottom_tab_bar_style.dart';

extension on Style {
  /// 栏高不含安全区。先解析主题和断点，避免 Div 再次用变体中的高度覆盖安全区。
  Style _withInset(BuildContext context, double inset) {
    final resolved = resolveEnvironment(context);
    final height = Style.resolveLength(resolved.height, double.infinity);
    if (height == null || inset == 0) return resolved;
    return resolved.copyWith(height: height + inset, xs: null, sm: null, md: null, lg: null, xl: null, onDark: null);
  }
}
