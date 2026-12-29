import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('胶囊左侧的条纹折射到左边缘，中心不偏移，右侧不串色', () async {
    // 无 Impeller 时也能用同一个片元程序采样：用画布提供引擎通常绑定的尺寸与底图。
    const bounds = Rect.fromLTWH(0, 0, 120, 44);
    Future<Image> render(void Function(Canvas) draw) async {
      final recorder = PictureRecorder();
      draw(.new(recorder));
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      final image = await picture.toImage(120, 44);
      addTearDown(image.dispose);
      return image;
    }

    final backdrop = await render((canvas) {
      canvas.drawRect(bounds, Paint()..color = const .new(0xff000000));
      final stripe = Paint()..color = const .new(0xffffffff);
      canvas.drawRect(const .fromLTWH(6, 0, 6, 44), stripe);
      canvas.drawRect(const .fromLTWH(59, 0, 2, 44), stripe);
    });
    final program = await FragmentProgram.fromAsset('shaders/button_lens.frag');
    final shader = program.fragmentShader()
      ..setFloat(0, bounds.width)
      ..setFloat(1, bounds.height)
      ..setImageSampler(0, backdrop);
    addTearDown(shader.dispose);
    final result = await render((canvas) => canvas.drawRect(bounds, Paint()..shader = shader));
    final pixels = (await result.toByteData())!;
    int value(int x) => pixels.getUint8((22 * 120 + x) * 4);

    expect(value(1), greaterThan(220));
    expect(value(58), 0);
    expect(value(59), 255);
    expect(value(61), 0);
    expect(value(118), lessThan(45));
  });
}
