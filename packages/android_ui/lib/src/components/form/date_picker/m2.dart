part of 'index.dart';

extension on AndroidDatePickerState {
  Widget _m2Header(BuildContext context, DateTime day, {required bool side}) {
    final header = PickerAppearance.header(Div.of(context));
    final labels = Localizations.of<material.MaterialLocalizations>(context, material.MaterialLocalizations);
    final caption = Div(
      style: const .new(maxLines: 1, softWrap: false),
      child: labels?.formatMediumDate(day) ?? widget.format(day),
    );
    return Div(
      style: .new(
        bgColor: header.background,
        color: header.ink,
        minHeight: side ? null : 100,
        direction: Directionality.of(context),
        alignment: side ? Alignment.center : AlignmentDirectional.centerStart,
        padding: side ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6) : const EdgeInsets.all(24),
        fontSize: 28,
      ),
      child: FittedBox(
        fit: .scaleDown,
        child: side && labels != null
            ? Column(
                mainAxisSize: .min,
                children: [
                  Div(style: const .new(fontSize: 22), child: labels.formatYear(day)),
                  caption,
                ],
              )
            : caption,
      ),
    );
  }
}
