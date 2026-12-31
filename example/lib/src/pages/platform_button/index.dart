import 'package:core_widgets/base_widgets.dart';
import 'package:flutter/widgets.dart';

class PlatformComponents {
  static PlatformComponents instance = PlatformComponents();
}

class DesktopComponents extends PlatformComponents{

}

class MobileComponents extends PlatformComponents{

}

class PlatfromCompoentExample extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Column(children: [

        ],
      ));
  }
}
