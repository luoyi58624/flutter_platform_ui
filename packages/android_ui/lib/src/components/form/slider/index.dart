import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Slider, SliderState;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useEffect, useMemoized;

import '../../../commons/shadow.dart';
import '../../feedback/tooltip/index.dart';

part 'm2.dart';
part 'm3.dart';

/// 单值和区间都直接使用基础滑块。通过 [Tokens.slider] 获取 Material 2 外观。
typedef AndroidSlider<D> = Slider<D>;
