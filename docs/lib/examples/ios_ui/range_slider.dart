import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Preview a time interval, then apply it on release.
@Preview(name: 'Time window', group: 'iOS', size: .new(394, 356))
Widget iosRangeSlider() => const IosApp(
  initialRoute: '/',
  home: IosPageScaffold(
    navigationBar: AppBar.buildToolbar(title: 'Hours'),
    child: Center(
      child: SizedBox(width: 360, child: Scroll.single(child: _Hours())),
    ),
  ),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosRangeSlider()));
}

class _Hours extends HookWidget {
  const _Hours();

  String _time(double hour) => '${hour.round().toString().padLeft(2, '0')}:00';

  @override
  Widget build(BuildContext context) {
    // #region usage
    final hours = useState<List<double>>([9, 16]);
    final delayed = useState(true);
    return Padding(
      padding: const .symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(
            style: const .new(fontSize: 16, fontWeight: .w600),
            child: '${_time(hours.value.first)} – ${_time(hours.value.last)}',
          ),
          Slider<List<double>>.range(
            disableSwap: true,
            min: 6,
            max: 22,
            step: 1,
            modelValue: hours,
            commitOnEnd: delayed.value,
            valueLabelFormat: (v, i) => '${i == 0 ? 'From' : 'To'} ${_time(v)}',
          ),
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              const Flexible(
                child: Div(style: .new(fontSize: 13), child: 'On release'),
              ),
              Switch(modelValue: delayed, semanticLabel: 'On release'),
            ],
          ),
          Button(onTap: (_) => hours.value = [9, 16], child: 'Reset'),
        ],
      ),
    );
    // #endregion usage
  }
}
