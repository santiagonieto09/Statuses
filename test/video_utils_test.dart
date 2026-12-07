import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/utils/video_utils.dart';

void main() {
  group('VideoUtils.effectiveAspectRatio', () {
    test('usa ancho/alto cuando no hay rotación', () {
      expect(
        VideoUtils.effectiveAspectRatio(width: 720, height: 1280),
        closeTo(0.5625, 1e-9),
      );
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 720,
          height: 1280,
          rotationCorrection: 0,
        ),
        closeTo(0.5625, 1e-9),
      );
    });

    test('invierte la relación con rotación de 90° o 270°', () {
      // Frame crudo 1280x720 con rotación 90° se muestra como 720x1280.
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 1280,
          height: 720,
          rotationCorrection: 90,
        ),
        closeTo(0.5625, 1e-9),
      );
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 1024,
          height: 576,
          rotationCorrection: 270,
        ),
        closeTo(0.5625, 1e-9),
      );
    });

    test('no invierte la relación con rotación de 180°', () {
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 1280,
          height: 720,
          rotationCorrection: 180,
        ),
        closeTo(1.7777777, 1e-6),
      );
    });

    test('devuelve 1.0 cuando el tamaño todavía no es válido', () {
      expect(
        VideoUtils.effectiveAspectRatio(width: 0, height: 0),
        1.0,
      );
      expect(
        VideoUtils.effectiveAspectRatio(width: 0, height: 720),
        1.0,
      );
    });
  });
}
