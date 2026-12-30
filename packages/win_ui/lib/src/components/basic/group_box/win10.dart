part of 'index.dart';

extension on ControlSkin {
  Widget get _win10Frame => Div(
    style: .new(
      options: classic ? const .new(pixelSnap: true, physicalPixels: true, isAntiAlias: false) : null,
      border: .all(
        borderColor: contrast
            ? ink
            : .new(
                dark
                    ? 0xff666666
                    : classic
                    ? 0xffdcdcdc
                    : 0xffd1d1d1,
              ),
      ),
      borderRadius: classic ? null : .zero,
    ),
  );
}
