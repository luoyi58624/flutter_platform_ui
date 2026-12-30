part of 'index.dart';

extension on _AndroidInputNumberState {
  Widget _step(InputThemeData appearance, bool increase, double width) => appearance.action(
    tapRegionGroup,
    width,
    increase ? '增加' : '减少',
    increase ? Icons.add : Icons.remove,
    (increase ? canIncrease : canDecrease) ? () => stepBy(increase ? 1 : -1, selectText: true) : null,
    color: appearance.caretStyle!.color,
  );
}
