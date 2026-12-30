part of 'index.dart';

extension on AndroidToast {
  Widget _buildM2(BuildContext context) {
    final vars = Div.of(context);
    final surface = vars.getStyle(Tokens.toast, style)!.resolveEnvironment(context);
    final bg = surface.bgColor!;
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    return Div(
      semantics: .new(container: true, properties: .new(liveRegion: true)),
      style: surface.copyWith(
        vars: {...?surface.vars, Tokens.currentBgColor: background, Tokens.currentColor: surface.color!},
      ),
      child: message,
    );
  }
}
